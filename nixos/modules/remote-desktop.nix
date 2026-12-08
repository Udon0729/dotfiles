{ config, pkgs, lib, ... }:

let
  lan = config.my.lanSubnet;

  # 配信中はHyprlandの仮想モニター(headless)を作ってそれだけを配信する。
  # - 解像度/fpsはMoonlightが要求した値(SUNSHINE_CLIENT_*)に合わせるので、
  #   Moonlight側を「ネイティブ」解像度にすればMacの画面比率で1:1になる(黒帯・にじみなし)。
  # - 物理モニターは配信中は無効化する(外出中に手元の画面へ映さない & Sunshineは
  #   先頭のwl_outputを選ぶので、仮想モニターだけにして取り違えを防ぐ)。
  # - 終了時は切り替え直前の物理モニター状態に戻す(nwg-displaysで設定を変えても追従する)。
  # 注意: Hyprlandは「無効化したheadless出力」を remove できず名前も再利用できなくなるので、
  #       仮想モニターは無効化せず必ず remove で消すこと。
  #       物理モニターを戻すときは disabled = false を明示しないと有効に戻らない。
  hyprctl = "/run/current-system/sw/bin/hyprctl";
  jq = "${pkgs.jq}/bin/jq";
  virtualMonitor = "STREAM";
  monitorRestoreFile = "\${XDG_RUNTIME_DIR}/sunshine-monitor-restore.lua";

  # 仮想モニター以外の全モニター(無効化中も含む)の右端のx座標を出力する
  rightEdge = pkgs.writeShellScript "sunshine-monitors-right-edge" ''
    ${hyprctl} monitors all -j | ${jq} --arg v "${virtualMonitor}" '
      [ .[] | select(.name != $v)
        | .x + ((if (.transform % 2) == 1 then .height else .width end) / .scale | ceil) ]
      | (max // 0)'
  '';

  streamDisplayStart = pkgs.writeShellScript "sunshine-display-start" ''
    set -eu
    state="${monitorRestoreFile}"
    v="${virtualMonitor}"
    w="''${SUNSHINE_CLIENT_WIDTH:-2560}"
    h="''${SUNSHINE_CLIENT_HEIGHT:-1664}"
    fps="''${SUNSHINE_CLIENT_FPS:-60}"

    # 有効な物理モニターの状態を保存(前回のundoが走らず残っている場合はそれを優先)
    if [ ! -e "$state" ]; then
      ${hyprctl} monitors -j | ${jq} -r --arg v "$v" '
        .[] | select(.name != $v)
        | "hl.monitor({ output = \"\(.name)\", mode = \"\(.width)x\(.height)@\(.refreshRate)\", position = \"\(.x)x\(.y)\", scale = \(.scale), bitdepth = \(if (.currentFormat | test("2101010")) then 10 else 8 end), vrr = \(if .vrr then 1 else 0 end), disabled = false })"
      ' > "$state"
    fi

    if ! ${hyprctl} monitors -j | ${jq} -e --arg v "$v" 'any(.[]; .name == $v)' >/dev/null; then
      ${hyprctl} output create headless "$v"
    fi
    # 座標の扱い:
    # - 物理モニターと座標が重なるとHyprlandが「モニターのレイアウトが不正」と警告するので、
    #   物理モニターが有効な間は仮想モニターを全モニター(無効化中も含む)の右端より右に置く。
    # - ただし配信中に仮想モニターが0x0以外にあると、Sunshineの絶対座標マウス(Macの
    #   トラックパッド)がずれるので、物理モニターを無効化した後で0x0へ移す。
    ${hyprctl} eval "hl.monitor({ output = \"$v\", mode = \"''${w}x''${h}@''${fps}\", position = \"$(${rightEdge})x0\", scale = 1 })"

    for o in $(${hyprctl} monitors -j | ${jq} -r --arg v "$v" '.[] | select(.name != $v) | .name'); do
      ${hyprctl} eval "hl.monitor({ output = \"$o\", disabled = true })"
    done

    ${hyprctl} eval "hl.monitor({ output = \"$v\", mode = \"''${w}x''${h}@''${fps}\", position = \"0x0\", scale = 1 })"

    # 後から作った出力にはawwwの壁紙が割り当てられず黒になるので、今の壁紙を表示する。
    # (ukishimaのwallpaper.shはpalette更新でhyprctl reloadし物理モニターを戻してしまうので使わない)
    st="''${XDG_STATE_HOME:-$HOME/.local/state}"
    pic=$(cat "$st/ukishima-wallpaper" 2>/dev/null || true)
    case "$pic" in
      *.[Mm][Pp]4|*.[Ww][Ee][Bb][Mm]|*.[Mm][Kk][Vv]|*.[Mm][Oo][Vv]) pic="$st/ukishima-wallpaper-still.png" ;;
    esac
    fit=$(${jq} -r '.wallpaperFit // "crop"' "$st/ukishima/flags.json" 2>/dev/null || echo crop)
    if [ -f "$pic" ]; then
      /run/current-system/sw/bin/awww img --outputs "$v" --resize "$fit" --transition-type none "$pic" || true
    fi

    # Sunshineの仮想シンクの音量がそのまま配信音量になる(PipeWireは3乗カーブで、15%だとほぼ無音)。
    # 配信中は音量キーがこのシンクを操作して下がったまま記憶されるので、開始時に100%へ戻す。
    for s in sink-sunshine-stereo sink-sunshine-surround51 sink-sunshine-surround71; do
      /run/current-system/sw/bin/pactl set-sink-mute "$s" 0 || true
      /run/current-system/sw/bin/pactl set-sink-volume "$s" 100% || true
    done

    # hypridleで画面が消えていると真っ黒になるので点けておく
    ${hyprctl} eval 'hl.dispatch(hl.dsp.dpms({ action = "on" }))'
  '';

  streamDisplayStop = pkgs.writeShellScript "sunshine-display-stop" ''
    set -u
    state="${monitorRestoreFile}"
    v="${virtualMonitor}"
    # 物理モニターを戻す前に、仮想モニターを0x0から右端へ逃がす(座標の重なり防止)
    mode=$(${hyprctl} monitors -j | ${jq} -r --arg v "$v" '.[] | select(.name == $v) | "\(.width)x\(.height)@\(.refreshRate)"')
    if [ -n "$mode" ]; then
      ${hyprctl} eval "hl.monitor({ output = \"$v\", mode = \"$mode\", position = \"$(${rightEdge})x0\", scale = 1 })"
    fi
    if [ -s "$state" ]; then
      ${hyprctl} eval "$(cat "$state")"
    fi
    rm -f "$state"
    # 物理モニターを戻せなかった場合の保険(monitors.luaを読み直す)
    if ! ${hyprctl} monitors -j | ${jq} -e --arg v "${virtualMonitor}" 'any(.[]; .name != $v)' >/dev/null; then
      ${hyprctl} reload
      sleep 1
    fi
    ${hyprctl} output remove "${virtualMonitor}" || true
  '';
in
{
  # どの機体でも既定で有効 (modules/default.nix が import する)。受け側にしない機体は
  # hosts/<名前>/default.nix に `my.remoteDesktop.enable = false;` と書く。
  options.my.remoteDesktop.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "リモートデスクトップの受け側 (wayvnc、Sunshine、SDDM から Hyprland への自動ログイン)。";
  };

  config = lib.mkIf config.my.remoteDesktop.enable {
  # 配信・自動ログインはどれもHyprlandセッションが前提。
  assertions = [
    {
      assertion = config.my.sessions.hyprland.enable;
      message = "remote-desktop.nix は my.sessions.hyprland.enable = true が前提です。";
    }
  ];

  # MacからのリモートデスクトップをHyprland上のwayvnc(VNC)で提供する。
  # Mac側は標準の「画面共有」で vnc://<このPCのIP> に接続する。
  # 認証情報は ~/.config/wayvnc/config(ユーザー管理, 権限600)に置く。

  environment.systemPackages = [ pkgs.wayvnc ];

  # Hyprlandにログインしている間だけ起動する(Plasmaセッションでは動かない)。
  systemd.user.services.wayvnc = {
    description = "wayvnc VNC server for Hyprland";
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    unitConfig.ConditionEnvironment = "HYPRLAND_INSTANCE_SIGNATURE";
    serviceConfig = {
      ExecStart = "${pkgs.wayvnc}/bin/wayvnc";
      Restart = "on-failure";
      RestartSec = 3;
    };
  };

  # 外出先・別Wi-Fi・Macのテザリングからは Tailscale 経由で接続する (tailscale.nix)。

  # 外出先でHyprlandが落ちる/ログアウトするとSDDMのログイン画面になり、Moonlightからは
  # パスワードを打てず復帰できない。SDDM起動時はHyprlandへ自動ログインさせる
  # (`sudo systemctl restart display-manager` でリモートから復帰できる)。
  # 既定セッション(my.sessions.default)は変えたくないので、autoLoginオプションではなく
  # SDDMの設定を直接書く。Relogin=falseなのでログアウト後は通常どおりログイン画面になる。
  services.displayManager.sddm.settings.Autologin = {
    User = config.my.user.name;
    Session = "hyprland.desktop";
    Relogin = false;
  };
  # 滑らかさ重視の配信は Sunshine(GPUでH.264/HEVCエンコード) + Mac側Moonlight。
  # Renoirの実測で1440pなら約144fpsエンコードできるので、Moonlight側で1440p/120fpsを指定する。
  # 設定・ペアリング用Web UIは https://localhost:47990 (このPC上からのみ)。
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true; # KMSキャプチャ用
    openFirewall = false; # 下でLAN/Tailscaleのみに限定して開ける
    settings = {
      encoder = "vaapi";
      adapter_name = "/dev/dri/renderD128";
      global_prep_cmd = builtins.toJSON [
        { do = "${streamDisplayStart}"; undo = "${streamDisplayStop}"; }
      ];
    };
  };

  # SunshineはCAP_SYS_NICEが許可されていればGPU(EGL)コンテキストを高優先度で作る。
  # NixOSモジュールはcap_sys_adminしか付けないので追加する(起動後に自分で不要分を落とす)。
  security.wrappers.sunshine.capabilities = lib.mkForce "cap_sys_admin,cap_sys_nice+p";

  # 仮想DualSense(ds5)エミュレーションに/dev/uhidが必要。nixpkgsのsunshineは
  # udevルールを同梱していないので、ログイン中のユーザーに権限を付与する。
  # uaccessは73-seat-late.rulesより前に付ける必要があるため70番で置く(extraRulesは99番で遅い)。
  services.udev.packages = [
    (pkgs.writeTextFile {
      name = "sunshine-uhid-udev-rules";
      destination = "/etc/udev/rules.d/70-sunshine-uhid.rules";
      text = ''
        KERNEL=="uhid", SUBSYSTEM=="misc", TAG+="uaccess"
      '';
    })
  ];

  # VNC/Sunshineのポートは自宅LAN(my.lanSubnet)からのみ許可する。未指定なら開けない
  # (Tailscale側は tailscale.nix の trustedInterfaces で許可済み)。
  networking.firewall.extraCommands = lib.mkIf (lan != null) ''
    iptables -A nixos-fw -p tcp -s ${lan} --dport 5900 -j nixos-fw-accept
    # Sunshine(Web UIの47990は除く)
    iptables -A nixos-fw -p tcp -s ${lan} -m multiport --dports 47984,47989,48010 -j nixos-fw-accept
    iptables -A nixos-fw -p udp -s ${lan} -m multiport --dports 47998:48000,48002,48010 -j nixos-fw-accept
  '';
  };
}
