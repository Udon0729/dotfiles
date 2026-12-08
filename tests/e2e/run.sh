#!/usr/bin/env bash
# run.sh — the handover test: run the "one command" against an empty VM and
# check the result against CRITERIA.md.
#
# Usage:
#   tests/e2e/run.sh                      # the committed HEAD, flow "install"
#   tests/e2e/run.sh --flow legacy-setup --rev <commit>   # main before the migration
#   tests/e2e/run.sh --work <dir>         # where the VM disk and results go
#   tests/e2e/run.sh --keep               # keep the VM disk afterwards
#   tests/e2e/run.sh --preseed            # put files in the home first (criterion G1)
#   tests/e2e/run.sh --user U --host H    # names used in the VM (default tester / e2evm)
#
# Nothing here touches this machine's system or home: the VM is a QEMU
# process run as this user, and everything is written under --work.
# Exit code 0 only when every criterion passes.
set -euo pipefail
# bash reads a script while it runs it; the braces make it read everything
# first, so editing this file during a run cannot change that run.
{
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"

FLOW=install
REV=HEAD
WORK="${E2E_WORK:-${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles-e2e}"
KEEP=0
PRESEED=0
E2E_HOST=e2evm
E2E_USER=tester
while [ $# -gt 0 ]; do
  case "$1" in
    --flow) FLOW="$2"; shift ;;
    --rev) REV="$2"; shift ;;
    --work) WORK="$2"; shift ;;
    --keep) KEEP=1 ;;
    --preseed) PRESEED=1 ;;
    --user) E2E_USER="$2"; shift ;;
    --host) E2E_HOST="$2"; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done
[ -f "$HERE/flows/$FLOW.sh" ] || { echo "no such flow: $FLOW" >&2; exit 2; }

say() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die() { echo "e2e: $*" >&2; exit 1; }

IDS=(A1 A2 B1 B2 B3 B4 B5 B6 B7 C1 C2 C3 C4 C5 C6 D1 D2 D3 D4 D5 E1 F1 F2 F3 F4 G1
  H1 H2 H3 H4 H5 H6 H7 H8 I1 I2 I3 J1 J2 J3 K1 L1 L2 L3 L4 M1)
SHARE="$WORK/share"
RESULTS="$SHARE/results"
SSH_PORT="${E2E_SSH_PORT:-2242}"
MEM="${E2E_MEM:-6144}"
CPUS="${E2E_CPUS:-4}"
DISK_SIZE="${E2E_DISK_SIZE:-80G}"
COMMAND_TIMEOUT=$((3 * 3600))
# A socket path must be short; the work directory may not be.
QMP="${XDG_RUNTIME_DIR:-/tmp}/e2e-qmp-$(printf %s "$WORK" | cksum | cut -d' ' -f1).sock"

mkdir -p "$WORK"
[ ! -e "$WORK/qemu.pid" ] || ! kill -0 "$(cat "$WORK/qemu.pid")" 2>/dev/null ||
  die "a VM from an earlier run is still running (pid $(cat "$WORK/qemu.pid"))"

# --- safety: the VM must not be able to pull real secrets from this machine --
# The VM reaches the network through QEMU's user-mode NAT, i.e. as this
# machine. Nothing in it holds a credential, but refuse to run where a
# keyless SSH login to this machine could succeed from it.
if grep -qE '^nameserver[[:space:]]+100\.100\.100\.100' /etc/resolv.conf; then
  die "this machine resolves names through Tailscale MagicDNS; the VM could find tailnet hosts"
fi
if (exec 3<>/dev/tcp/127.0.0.1/22) 2>/dev/null; then
  ssh -o BatchMode=yes -o PreferredAuthentications=none -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 127.0.0.1 true 2>/dev/null &&
    die "sshd on this machine accepts logins without a key; refusing to start a VM next to it"
fi

E2E_REPO_IN_VM=/home/$E2E_USER/dotfiles
E2E_UPDATE_CMD=""
E2E_KEY_FILES=/var/lib/sops-nix/key.txt
# The host name the empty machine was installed with. The flow may change it.
BASE_HOSTNAME="$E2E_HOST"
source "$HERE/flows/$FLOW.sh"

# --- tools and the empty machine --------------------------------------------
say "building the harness tools and the empty NixOS image"
[ -f "$WORK/id" ] || ssh-keygen -q -t ed25519 -N '' -C e2e-harness -f "$WORK/id"
for attr in tools ovmf image; do
  nix-build "$HERE/base-image.nix" -A "$attr" -o "$WORK/nix-$attr" \
    --argstr authorizedKey "$(cat "$WORK/id.pub")" --argstr user "$E2E_USER" --argstr hostName "$BASE_HOSTNAME" \
    > "$WORK/build-$attr.log" 2>&1 || { tail -20 "$WORK/build-$attr.log" >&2; die "could not build $attr"; }
done
export PATH="$WORK/nix-tools/bin:$PATH"
OVMF="$(echo "$WORK"/nix-ovmf*/FV)"
IMAGE="$WORK/nix-image/nixos.qcow2"
[ -f "$IMAGE" ] || die "image not built"

# --- the commit under test and the dummy secrets -----------------------------
say "preparing $REV ($(git -C "$REPO" rev-parse --short "$REV")) and dummy secrets"
rm -rf "$SHARE" "$WORK/src" "$WORK/disk.qcow2" "$WORK/vars.fd" "$WORK/secret-input"
mkdir -p "$RESULTS" "$SHARE/repo" "$SHARE/guest" "$SHARE/fixtures/secrets" "$WORK/src"
git -C "$REPO" archive "$REV" | tar -x -C "$SHARE/repo"
cp "$HERE"/guest/* "$HERE/expected-commands.txt" "$SHARE/guest/"

# A working copy, as the owner would have it: the flow adds the new host to
# it the way the README says.
cp -a "$SHARE/repo/." "$WORK/src/"
git -C "$WORK/src" init -q -b main
git -C "$WORK/src" add -A
git -C "$WORK/src" -c user.name=e2e -c user.email=e2e@invalid commit -q -m "commit under test"

FX="$SHARE/fixtures/secrets"
marker="E2E-DUMMY-$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')"
mkdir -p "$FX/.ssh" "$FX/.config/hypr/scripts/quickshell/calendar"
ssh-keygen -q -t ed25519 -N '' -C e2e-dummy-user-key -f "$FX/.ssh/id_ed25519"
printf '# %s-config\nHost dummy\n  HostName dummy.invalid\n  User nobody\n' "$marker" > "$FX/.ssh/config"
printf 'dummy.invalid %s\n' "$(cut -d' ' -f1,2 "$FX/.ssh/id_ed25519.pub")" > "$FX/.ssh/known_hosts"
printf 'OPENWEATHER_KEY=%s-weather\n' "$marker" > "$FX/.config/hypr/scripts/quickshell/calendar/.env"
# Line 2 of an OpenSSH key is the same in every key; line 3 is not.
{ echo "$marker"; sed -n 3p "$FX/.ssh/id_ed25519"; } > "$SHARE/fixtures/markers"
# The dummy GitHub token, new on every run so that no copy of it can already
# be in the repository or the store (criteria I1-I3).
printf 'gho_e2e%s\n' "$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')" > "$SHARE/fixtures/gh-token"
# A certificate for the stand-in GitHub API of criterion I2.
mkdir -p "$SHARE/fixtures/tls"
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=api.github.com \
  -addext 'subjectAltName=DNS:api.github.com' \
  -keyout "$SHARE/fixtures/tls/key.pem" -out "$SHARE/fixtures/tls/cert.pem" 2> /dev/null ||
  die "could not make the certificate for the stand-in GitHub API"
chmod 644 "$SHARE/fixtures/tls/key.pem"
# Dummy large assets: a few files in each directory targets.sh lists (J2).
( source "$SHARE/repo/targets.sh"; printf '%s\n' "${ASSET_DIRS[@]}" ) > "$SHARE/fixtures/asset-dirs"
while IFS= read -r d; do
  mkdir -p "$SHARE/fixtures/assets/$d/nested"
  head -c 300000 /dev/urandom > "$SHARE/fixtures/assets/$d/e2e-asset.bin"
  echo "$marker asset in $d" > "$SHARE/fixtures/assets/$d/nested/e2e-asset.txt"
done < "$SHARE/fixtures/asset-dirs"
# The wallpaper the first session restores (state/hyprland-capsule/wallpaper)
# has to be among the fetched assets (L4).
first_wallpaper="$(sed 's|^@HOME@/||' "$SHARE/repo/state/hyprland-capsule/wallpaper")"
mkdir -p "$SHARE/fixtures/assets/$(dirname "$first_wallpaper")"
head -c 20000 /dev/urandom > "$SHARE/fixtures/assets/$first_wallpaper"


# --- VM ----------------------------------------------------------------------
vssh() {
  local user=$1; shift
  ssh -i "$WORK/id" -p "$SSH_PORT" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o LogLevel=ERROR -o BatchMode=yes -o ConnectTimeout=10 "$user@127.0.0.1" "$@"
}
qmp() {
  printf '{"execute":"qmp_capabilities"}\n{"execute":"%s"}\n' "$1" |
    socat -t 2 - "UNIX-CONNECT:$QMP" > /dev/null 2>&1 || true
}
vm_running() { [ -e "$WORK/qemu.pid" ] && kill -0 "$(cat "$WORK/qemu.pid")" 2>/dev/null; }
vm_start() { # extra qemu arguments
  qemu-system-x86_64 -enable-kvm -cpu host -smp "$CPUS" -m "$MEM" -machine q35 \
    -drive "if=pflash,format=raw,readonly=on,file=$OVMF/OVMF_CODE.fd" \
    -drive "if=pflash,format=raw,file=$WORK/vars.fd" \
    -drive "file=$WORK/disk.qcow2,if=virtio,cache=unsafe,discard=unmap" \
    -netdev "user,id=n0,hostfwd=tcp:127.0.0.1:$SSH_PORT-:22" -device virtio-net-pci,netdev=n0 \
    -virtfs "local,path=$SHARE,mount_tag=e2e,security_model=none" \
    -device virtio-rng-pci -vga virtio -display none \
    -serial "file:$WORK/serial.log" -qmp "unix:$QMP,server,nowait" \
    -pidfile "$WORK/qemu.pid" -daemonize "$@"
}
vm_stop() { # ask politely, then insist
  local i
  vm_running || return 0
  qmp system_powerdown
  for i in $(seq 60); do vm_running || return 0; sleep 2; done
  qmp quit
  for i in $(seq 10); do vm_running || return 0; sleep 1; done
  kill "$(cat "$WORK/qemu.pid")" 2>/dev/null || true
}
vm_wait_ssh() {
  local i
  for i in $(seq 90); do vssh root true 2>/dev/null && return 0; sleep 2; done
  die "the VM did not come up (see $WORK/serial.log)"
}
cleanup() {
  vm_stop
  [ "$KEEP" = 1 ] || rm -f "$WORK/disk.qcow2"
  rm -rf "$WORK/secret-input"
}
trap cleanup EXIT

interactive() { echo "$*" >> "$RESULTS/interactive.log"; }
record() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$RESULTS/harness.tsv"; }

# Run a command in the VM as a user and wait for it. sshd goes away when
# the machine switches to the new system, so the command is detached and
# its result is read from the shared directory, not from the connection.
vm_command() { # <user> <command>
  local i
  printf '%s\n' "$2" > "$SHARE/guest/command.sh"
  vssh "$1" "nohup setsid bash -lc '
      timeout $COMMAND_TIMEOUT bash /run/e2e/guest/command.sh < /dev/null > /run/e2e/results/command.out 2>&1
      echo \$? > /run/e2e/results/command.exit' > /dev/null 2>&1 &"
  for i in $(seq $((COMMAND_TIMEOUT / 10 + 30))); do
    [ -e "$RESULTS/command.exit" ] && break
    vm_running || { echo "the VM stopped while the command was running"; return 99; }
    sleep 10
  done
  cat "$RESULTS/command.out" 2>/dev/null
  [ -e "$RESULTS/command.exit" ] || { echo "no result after $COMMAND_TIMEOUT s"; return 124; }
  return "$(cat "$RESULTS/command.exit")"
}

write_env() {
  cat > "$SHARE/env" <<ENV
E2E_HOST=$(printf %q "$E2E_HOST")
E2E_USER=$(printf %q "$E2E_USER")
E2E_REPO_IN_VM=$(printf %q "$E2E_REPO_IN_VM")
E2E_UPDATE_CMD=$(printf %q "$E2E_UPDATE_CMD")
E2E_KEY_FILES=$(printf %q "$E2E_KEY_FILES")
ENV
}
# Boot the machine and have it run a script from guest/ as root. The unit
# reaches the booted system as systemd credentials in the SMBIOS tables, so
# the configuration under test is not modified for it.
vm_boot_script() { # <script in guest/>
  local unit dropin
  unit='[Unit]
Description=Handover test: '"$1"'
[Service]
Type=simple
ExecStart=/run/current-system/sw/bin/bash -c "PATH=/run/current-system/sw/bin; modprobe 9pnet_virtio; mkdir -p /run/e2e; mountpoint -q /run/e2e || mount -t 9p -o trans=virtio,version=9p2000.L,msize=262144 e2e /run/e2e; exec bash /run/e2e/guest/'"$1"'"
'
  dropin='[Unit]
Wants=e2e-check.service
'
  vm_start \
    -smbios "type=11,value=io.systemd.credential.binary:systemd.extra-unit.e2e-check.service=$(printf %s "$unit" | base64 -w0)" \
    -smbios "type=11,value=io.systemd.credential.binary:systemd.unit-dropin.multi-user.target=$(printf %s "$dropin" | base64 -w0)"
}
# Run a command as the user on a machine that was already handed over: it
# has no sshd any more, so the machine is restarted and runs the command
# itself (guest/step.sh), then powers off.
vm_boot_command() { # <command>
  local deadline
  vm_stop
  write_env
  printf '%s\n' "$1" > "$SHARE/guest/command.sh"
  rm -f "$RESULTS/command.exit" "$RESULTS/command.out" "$RESULTS/step.done"
  vm_boot_script step.sh
  deadline=$(($(date +%s) + COMMAND_TIMEOUT + 600))
  while [ ! -e "$RESULTS/step.done" ] && vm_running && [ "$(date +%s)" -lt "$deadline" ]; do sleep 10; done
  vm_stop
  cat "$RESULTS/command.out" 2> /dev/null
  [ -e "$RESULTS/command.exit" ] || { echo "the machine did not finish the command (see step.log, serial.log)"; return 124; }
  return "$(cat "$RESULTS/command.exit")"
}

say "booting the empty machine"
qemu-img create -q -f qcow2 -b "$IMAGE" -F qcow2 "$WORK/disk.qcow2" "$DISK_SIZE"
install -m 644 "$OVMF/OVMF_VARS.fd" "$WORK/vars.fd"
vm_start
vm_wait_ssh
vssh root 'mkdir -p /run/e2e && mount -t 9p -o trans=virtio,version=9p2000.L,msize=262144 e2e /run/e2e'

say "flow '$FLOW': the one command"
flow_prepare
if [ "$PRESEED" = 1 ]; then
  # Files that are in the way, as on a machine that was set up by copying.
  vssh "$E2E_USER" 'mkdir -p ~/.config/hypr ~/.ssh && chmod 700 ~/.ssh &&
    for f in ~/.config/hypr/old-file ~/.bashrc ~/.ssh/config; do echo "e2e earlier content" > "$f"; done'
  touch "$SHARE/preseed"
fi
echo "$FLOW_COMMAND_SHOWN" | tee "$RESULTS/command.txt"
start=$(date +%s)
rc=0
flow_run > "$RESULTS/command.log" 2>&1 || rc=$?
elapsed=$(($(date +%s) - start))
echo "exit code $rc after $((elapsed / 60)) min"
if [ "$rc" = 0 ] && [ "$elapsed" -le "$COMMAND_TIMEOUT" ]; then
  record A2 PASS "exit 0 in $((elapsed / 60)) min"
else
  record A2 FAIL "exit code $rc after $((elapsed / 60)) min: $(grep -v '^[[:space:]]*$' "$RESULTS/command.log" | tail -4 | tr '\n\t' '  ' | cut -c1-500)"
fi
if [ -s "$RESULTS/m1.tsv" ]; then cat "$RESULTS/m1.tsv" >> "$RESULTS/harness.tsv"
else record M1 PASS "not exercised in this run (flow '$FLOW' installs once)"; fi
# (command.out is the last command run on the machine)
if grep -qE 'Still by hand|Not finished' "$RESULTS/command.out"; then
  record L3 FAIL "the command's output lists work left to do: $(grep -A4 -E 'Still by hand|Not finished' "$RESULTS/command.out" | tr '\n\t' '  ' | cut -c1-300)"
else
  record L3 PASS "the command's output lists nothing left to do by hand"
fi
if [ -s "$RESULTS/interactive.log" ]; then
  record A1 FAIL "$(tr '\n\t' '; ' < "$RESULTS/interactive.log" | cut -c1-500)"
else
  record A1 PASS "one command, no input asked"
fi

say "restarting the machine for the checks"
vm_stop
write_env
vm_boot_script postboot.sh
deadline=$(($(date +%s) + ${E2E_CHECK_TIMEOUT:-7200}))
while [ ! -e "$RESULTS/done" ] && vm_running && [ "$(date +%s)" -lt "$deadline" ]; do sleep 10; done
if [ ! -e "$RESULTS/done" ]; then
  printf '{"execute":"qmp_capabilities"}\n{"execute":"screendump","arguments":{"filename":"%s"}}\n' \
    "$RESULTS/screen.ppm" | socat -t 3 - "UNIX-CONNECT:$QMP" > /dev/null 2>&1 || true
fi
vm_stop

# --- names (F) ---------------------------------------------------------------
hits=$(git -C "$WORK/src" grep -n munaoka -- . ':!nixos/hosts' ':!machines' ':!tests/e2e' | head -200 || true)
if [ -z "$hits" ]; then record F2 PASS "no 'munaoka' outside nixos/hosts and machines"
else
  printf '%s\n' "$hits" > "$RESULTS/f2-hits.txt"
  record F2 FAIL "$(printf '%s\n' "$hits" | wc -l) lines name munaoka (first: $(printf '%s\n' "$hits" | head -3 | cut -c1-120 | tr '\n\t' '; '))"
fi
hits=$(git -C "$WORK/src" grep -nE 'ASSET_HOST=nixos|hosts/nixos|machines/nixos|#nixos\b|nixosConfigurations\.nixos\b' \
  -- . ':!nixos/hosts' ':!machines' ':!tests/e2e' | head -200 || true)
if [ -z "$hits" ]; then record F3 PASS "nothing assumes the host name nixos"
else
  printf '%s\n' "$hits" > "$RESULTS/f3-hits.txt"
  record F3 FAIL "$(printf '%s\n' "$hits" | wc -l) lines assume host 'nixos' (first: $(printf '%s\n' "$hits" | head -3 | cut -c1-120 | tr '\n\t' '; '))"
fi

# --- the asset source is not written into the shared part (J3) ---------------
defs=$(git -C "$WORK/src" grep -nE '^[[:space:]]*(export[[:space:]]+)?ASSET_(SOURCE|HOST)=' -- . ':!tests' |
  cut -d: -f1 | sort -u | tr '\n' ' ' || true)
src_default=$(cd "$WORK/src" && env -u DOTFILES_ASSET_SOURCE -u ASSET_SOURCE \
  bash -c 'source ./targets.sh; printf %s "${ASSET_SOURCE-<unset>}"' 2> /dev/null || true)
if [ "$defs" != "targets.sh " ]; then
  record J3 FAIL "the asset source must be set in targets.sh and nowhere else; it is assigned in: ${defs:-no file}"
elif [ -n "$src_default" ]; then
  record J3 FAIL "targets.sh names a machine as the asset source: '$src_default'"
elif ! grep -q tailscale "$WORK/src/fetch-assets.sh"; then
  record J3 FAIL "with no source set, fetch-assets.sh does not look for one on the tailnet"
else
  record J3 PASS "one setting in targets.sh, empty by default: the tailnet is searched"
fi

# --- report ------------------------------------------------------------------
say "results"
cat "$RESULTS/harness.tsv" "$RESULTS/checks.tsv" 2>/dev/null > "$RESULTS/all.tsv" || true
registered=$(git -C "$REPO" grep -lwE "$E2E_USER|$E2E_HOST" "$REV" -- . ':!tests/e2e' | head -3 || true)
if [ "$E2E_USER" = munaoka ] || [ "$E2E_HOST" = nixos ]; then
  record F1 FAIL "run with user '$E2E_USER' and host '$E2E_HOST': not different from the current machine"
elif [ -n "$registered" ]; then
  record F1 FAIL "user '$E2E_USER' or host '$E2E_HOST' already appears in the commit: $(echo $registered)"
elif [ "$(grep -c $'\tPASS\t' "$RESULTS/all.tsv")" -ge $(( ${#IDS[@]} - 1 )) ]; then
  record F1 PASS "all other criteria pass as $E2E_USER@$E2E_HOST"
else
  record F1 FAIL "other criteria fail as $E2E_USER@$E2E_HOST"
fi
cat "$RESULTS/harness.tsv" "$RESULTS/checks.tsv" 2>/dev/null > "$RESULTS/all.tsv" || true
fails=0
{
  echo "# 通しテストの結果"
  echo
  echo "- 対象: \`$(git -C "$REPO" rev-parse --short "$REV")\` ($(git -C "$REPO" log -1 --format=%s "$REV"))"
  echo "- 流れ: \`$FLOW\`、VM のユーザー \`$E2E_USER\`、ホスト名 \`$E2E_HOST\`"
  echo "- コマンド: \`$(cat "$RESULTS/command.txt")\`"
  if [ -s "$RESULTS/stand-ins.txt" ]; then
    echo "- テストでの置き換え:"
    sed 's/^/  - /' "$RESULTS/stand-ins.txt"
  fi
  echo
  echo "| ID | 結果 | 詳細 |"
  echo "|---|---|---|"
  for id in "${IDS[@]}"; do
    line=$(grep -m1 "^$id	" "$RESULTS/all.tsv" || true)
    if [ -z "$line" ]; then
      status=FAIL
      detail="検査が走らなかった (再起動後の機体が検査ユニットを実行するところまで到達していない)"
    else
      status=$(printf '%s' "$line" | cut -f2)
      detail=$(printf '%s' "$line" | cut -f3 | sed 's/|/\\|/g')
    fi
    [ "$status" = PASS ] || fails=$((fails + 1))
    echo "| $id | $status | $detail |"
  done
  echo
  echo "不合格: $fails / ${#IDS[@]}"
} > "$RESULTS/summary.md"
cat "$RESULTS/summary.md"
mkdir -p "$WORK/results-$FLOW"
cp -a "$RESULTS/." "$WORK/results-$FLOW/"
echo
echo "logs: $WORK/results-$FLOW"
[ "$fails" = 0 ]
exit
}
