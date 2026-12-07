#!/usr/bin/env python3
"""Read-only health monitor for the NixOS homeserver and remote lab servers."""

from __future__ import annotations

import concurrent.futures
import json
import os
import shutil
import subprocess
import time
import urllib.request
from pathlib import Path
from typing import Any

STATE_DIR = Path(os.environ.get("HOMESERVER_MONITOR_DIR", "/var/lib/homeserver-monitor"))
STATUS_FILE = STATE_DIR / "status.json"
ALERT_STATE_FILE = STATE_DIR / "alert-state.json"
NTFY_URL = os.environ.get("HOMESERVER_NTFY_URL", "http://127.0.0.1:2586/server-alerts")
ALERT_REPEAT_SECONDS = 6 * 3600

LOCAL_SYSTEM_SERVICES = [
    "adguardhome",
    "ntfy-sh",
    "uptime-kuma",
    "caddy",
    "tailscaled",
]
LOCAL_USER_SERVICES = [
    "orca-desktop",
    "sunshine",
    "wayvnc",
]

REMOTE_HOSTS = [
    {
        "name": "freccia",
        "check_gpu": True,
        "check_orca": True,
        "mounts": [
            {"path": "/", "alert_pct": 95, "alert_free_gb": None},
        ],
    },
    {
        "name": "thalys",
        "check_gpu": True,
        "check_orca": True,
        "mounts": [
            {"path": "/", "alert_pct": 95, "alert_free_gb": None},
            {"path": "/disk/ssd14ta", "alert_pct": None, "alert_free_gb": 100},
            {"path": "/disk/ssd14tb", "alert_pct": None, "alert_free_gb": None},
            {"path": "/disk/ssd14td", "alert_pct": None, "alert_free_gb": None},
            {"path": "/backup", "alert_pct": None, "alert_free_gb": None},
        ],
    },
    {
        "name": "lyria",
        "check_gpu": True,
        "check_orca": False,  # port 6768 on lyria belongs to another user
        "mounts": [
            {"path": "/", "alert_pct": 95, "alert_free_gb": None},
            {"path": "/data", "alert_pct": None, "alert_free_gb": None},
        ],
    },
    {
        "name": "kanolab",
        "check_gpu": False,
        "check_orca": True,
        "mounts": [
            {"path": "/", "alert_pct": 95, "alert_free_gb": None},
        ],
    },
]


def read_text(path: Path) -> str | None:
    try:
        return path.read_text().strip()
    except OSError:
        return None


def read_hwmon() -> dict[str, float | None]:
    result: dict[str, float | None] = {
        "cpu_temp_c": None,
        "gpu_temp_c": None,
        "power_w": None,
    }
    hwmon_root = Path("/sys/class/hwmon")
    if not hwmon_root.exists():
        return result
    for entry in hwmon_root.iterdir():
        name = read_text(entry / "name")
        if name == "k10temp":
            val = read_text(entry / "temp1_input")
            if val and val.isdigit():
                result["cpu_temp_c"] = round(int(val) / 1000.0, 1)
        elif name == "amdgpu":
            tval = read_text(entry / "temp1_input")
            if tval and tval.isdigit():
                result["gpu_temp_c"] = round(int(tval) / 1000.0, 1)
            pval = read_text(entry / "power1_average") or read_text(entry / "power1_input")
            if pval and pval.isdigit():
                result["power_w"] = round(int(pval) / 1_000_000.0, 1)
    return result


def read_meminfo() -> dict[str, float]:
    info: dict[str, int] = {}
    raw = read_text(Path("/proc/meminfo")) or ""
    for line in raw.splitlines():
        parts = line.split()
        if len(parts) >= 2 and parts[1].isdigit():
            info[parts[0].rstrip(":")] = int(parts[1]) * 1024
    total = info.get("MemTotal", 0)
    avail = info.get("MemAvailable", 0)
    used = max(total - avail, 0)
    gb = 1024 ** 3
    return {
        "total_gb": round(total / gb, 1),
        "used_gb": round(used / gb, 1),
        "avail_gb": round(avail / gb, 1),
        "used_pct": round((used / total) * 100, 1) if total else 0.0,
    }


def check_unit_active(unit: str, user: bool = False) -> str:
    cmd = ["systemctl"]
    if user:
        cmd.append("--user")
    cmd.extend(["is-active", unit])
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
        return proc.stdout.strip() or "unknown"
    except Exception:
        return "error"


def collect_local() -> tuple[dict[str, Any], dict[str, str]]:
    alerts: dict[str, str] = {}
    hw = read_hwmon()
    mem = read_meminfo()
    du = shutil.disk_usage("/")
    gb = 1024 ** 3
    disk = {
        "path": "/",
        "total_gb": round(du.total / gb, 1),
        "used_gb": round(du.used / gb, 1),
        "free_gb": round(du.free / gb, 1),
        "used_pct": round((du.used / du.total) * 100, 1) if du.total else 0.0,
    }
    load_raw = (read_text(Path("/proc/loadavg")) or "0 0 0").split()[:3]
    uptime_raw = (read_text(Path("/proc/uptime")) or "0").split()[0]

    services: dict[str, str] = {}
    for svc in LOCAL_SYSTEM_SERVICES:
        st = check_unit_active(svc, user=False)
        services[svc] = st
        if st != "active":
            alerts[f"nixos:svc:{svc}"] = f"nixos のサービス {svc} が停止中 ({st})"
    for svc in LOCAL_USER_SERVICES:
        st = check_unit_active(svc, user=True)
        services[svc] = st
        if svc == "orca-desktop" and st != "active":
            alerts[f"nixos:svc:{svc}"] = f"nixos の {svc} が停止中 ({st})"

    if disk["free_gb"] < 20.0:
        alerts["nixos:disk:/"] = (
            f"nixos の / 空き容量が {disk['free_gb']} GB に低下 ({disk['used_pct']}%)"
        )
    if hw["cpu_temp_c"] is not None and hw["cpu_temp_c"] >= 85.0:
        alerts["nixos:temp"] = f"nixos の CPU 温度が高温 ({hw['cpu_temp_c']}°C)"

    data = {
        "hostname": "nixos",
        "uptime_sec": int(float(uptime_raw)),
        "loadavg": load_raw,
        "cpu_temp_c": hw["cpu_temp_c"],
        "gpu_temp_c": hw["gpu_temp_c"],
        "power_w": hw["power_w"],
        "memory": mem,
        "disk": disk,
        "services": services,
    }
    return data, alerts


def collect_remote(spec: dict[str, Any]) -> tuple[dict[str, Any], dict[str, str]]:
    name = spec["name"]
    alerts: dict[str, str] = {}
    mount_paths = [m["path"] for m in spec["mounts"]]
    mount_args = " ".join(mount_paths)

    remote_cmd = (
        f"echo '__DF__'; df -B1 --output=target,size,used,avail,pcent {mount_args} 2>/dev/null || true; "
        "echo '__GPU__'; "
        "(command -v nvidia-smi >/dev/null 2>&1 && "
        "nvidia-smi --query-gpu=index,name,utilization.gpu,memory.used,memory.total,temperature.gpu "
        "--format=csv,noheader,nounits 2>/dev/null) || true; "
        "echo '__ORCA__'; "
        "(pgrep -u kmunaoka -f 'daemon-entry\\.js' >/dev/null 2>&1 && echo up) || echo down"
    )

    try:
        proc = subprocess.run(
            [
                "ssh",
                "-o",
                "BatchMode=yes",
                "-o",
                "ConnectTimeout=5",
                "-o",
                "StrictHostKeyChecking=accept-new",
                name,
                remote_cmd,
            ],
            capture_output=True,
            text=True,
            timeout=12,
        )
    except subprocess.TimeoutExpired:
        alerts[f"{name}:ssh"] = f"{name} への SSH がタイムアウト"
        return {"name": name, "reachable": False, "error": "SSH timeout"}, alerts
    except Exception as exc:
        alerts[f"{name}:ssh"] = f"{name} への SSH チェック失敗: {exc}"
        return {"name": name, "reachable": False, "error": str(exc)}, alerts

    if proc.returncode != 0:
        err = (proc.stderr or f"exit {proc.returncode}").strip().splitlines()[0]
        alerts[f"{name}:ssh"] = f"{name} に SSH 接続不可 ({err})"
        return {"name": name, "reachable": False, "error": err}, alerts

    sections: dict[str, list[str]] = {"DF": [], "GPU": [], "ORCA": []}
    current: str | None = None
    for line in proc.stdout.splitlines():
        if line == "__DF__":
            current = "DF"
        elif line == "__GPU__":
            current = "GPU"
        elif line == "__ORCA__":
            current = "ORCA"
        elif current is not None and line.strip():
            sections[current].append(line.strip())

    # Parse df output
    df_map: dict[str, dict[str, Any]] = {}
    gb = 1024 ** 3
    for line in sections["DF"]:
        if line.startswith("Mounted"):
            continue
        parts = line.split()
        if len(parts) < 5:
            continue
        target, size_b, used_b, avail_b, pcent = parts[0], parts[1], parts[2], parts[3], parts[4]
        try:
            df_map[target] = {
                "path": target,
                "total_gb": round(int(size_b) / gb, 1),
                "used_gb": round(int(used_b) / gb, 1),
                "free_gb": round(int(avail_b) / gb, 1),
                "used_pct": int(pcent.rstrip("%")),
            }
        except ValueError:
            continue

    disks: list[dict[str, Any]] = []
    for m in spec["mounts"]:
        d = df_map.get(m["path"])
        if not d:
            continue
        d["monitored"] = (m["alert_pct"] is not None) or (m["alert_free_gb"] is not None)
        disks.append(d)
        if m["alert_free_gb"] is not None and d["free_gb"] < m["alert_free_gb"]:
            alerts[f"{name}:disk:{m['path']}"] = (
                f"{name}:{m['path']} の空き容量が {d['free_gb']} GB に低下 ({d['used_pct']}%)"
            )
        elif m["alert_pct"] is not None and d["used_pct"] >= m["alert_pct"]:
            alerts[f"{name}:disk:{m['path']}"] = (
                f"{name}:{m['path']} の使用率が {d['used_pct']}% (空き {d['free_gb']} GB)"
            )

    # Parse GPUs
    gpus: list[dict[str, Any]] = []
    if spec["check_gpu"]:
        for line in sections["GPU"]:
            parts = [p.strip() for p in line.split(",")]
            if len(parts) < 6:
                continue
            try:
                idx = int(parts[0])
                gname = parts[1]
                util = int(float(parts[2]))
                mem_used = int(float(parts[3]))
                mem_total = int(float(parts[4]))
                temp = int(float(parts[5]))
                idle = (mem_used < 1000) and (util < 10)
                gpus.append(
                    {
                        "index": idx,
                        "name": gname,
                        "util_pct": util,
                        "mem_used_mib": mem_used,
                        "mem_total_mib": mem_total,
                        "temp_c": temp,
                        "idle": idle,
                    }
                )
            except ValueError:
                continue

    orca_status: str = "n/a"
    if spec["check_orca"]:
        orca_status = sections["ORCA"][0] if sections["ORCA"] else "down"
        if orca_status != "up":
            alerts[f"{name}:orca"] = f"{name} の kmunaoka Orca daemon が停止中"

    data = {
        "name": name,
        "reachable": True,
        "orca": orca_status,
        "disks": disks,
        "gpus": gpus,
        "gpus_idle": sum(1 for g in gpus if g["idle"]),
        "gpus_total": len(gpus),
    }
    return data, alerts


def send_ntfy(title: str, body: str, priority: str = "default", tags: str = "computer") -> None:
    req = urllib.request.Request(
        NTFY_URL,
        data=body.encode("utf-8"),
        method="POST",
        headers={
            "Title": title,
            "Priority": priority,
            "Tags": tags,
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=5):
            pass
    except Exception:
        pass


def process_alerts(active_alerts: dict[str, str], now: float) -> None:
    prev: dict[str, dict[str, Any]] = {}
    if ALERT_STATE_FILE.exists():
        try:
            prev = json.loads(ALERT_STATE_FILE.read_text())
        except Exception:
            prev = {}

    next_state: dict[str, dict[str, Any]] = {}
    to_notify: list[str] = []
    recovered: list[str] = []

    for key, msg in active_alerts.items():
        old = prev.get(key)
        if old is None or (now - old.get("last_sent", 0)) >= ALERT_REPEAT_SECONDS:
            to_notify.append(msg)
            next_state[key] = {"message": msg, "last_sent": now}
        else:
            next_state[key] = {"message": msg, "last_sent": old["last_sent"]}

    for key, old in prev.items():
        if key not in active_alerts:
            recovered.append(old.get("message", key))

    tmp = ALERT_STATE_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(next_state, ensure_ascii=False, indent=2))
    tmp.replace(ALERT_STATE_FILE)

    if to_notify:
        send_ntfy(
            title=f"Server Alert ({len(to_notify)})",
            body="\n".join(f"- {m}" for m in to_notify),
            priority="high",
            tags="warning",
        )
    if recovered:
        send_ntfy(
            title=f"Server Recovered ({len(recovered)})",
            body="\n".join(f"- 復旧: {m}" for m in recovered),
            priority="low",
            tags="white_check_mark",
        )


def main() -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    now = time.time()

    local_data, all_alerts = collect_local()

    remotes: list[dict[str, Any]] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=len(REMOTE_HOSTS)) as pool:
        futures = {pool.submit(collect_remote, spec): spec["name"] for spec in REMOTE_HOSTS}
        results_by_name: dict[str, dict[str, Any]] = {}
        for fut in concurrent.futures.as_completed(futures):
            rdata, ralerts = fut.result()
            results_by_name[rdata["name"]] = rdata
            all_alerts.update(ralerts)
        for spec in REMOTE_HOSTS:
            remotes.append(results_by_name[spec["name"]])

    payload = {
        "updated_at": time.strftime("%Y-%m-%d %H:%M:%S %Z", time.localtime(now)),
        "updated_epoch": int(now),
        "alerts": list(all_alerts.values()),
        "local": local_data,
        "remotes": remotes,
    }

    tmp = STATUS_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2))
    os.chmod(tmp, 0o644)
    tmp.replace(STATUS_FILE)

    process_alerts(all_alerts, now)


if __name__ == "__main__":
    main()
