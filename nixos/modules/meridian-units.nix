{ config, lib, ... }:

# Meridian セッションのユーザーユニット。
#
# セッションのスクリプト (~/.config/hypr/meridian/scripts/session) は
# `systemctl --user start hyprland-meridian.target` で部品 (壁紙、Waybar、通知、
# 入力メソッド、クリップボード履歴、アイドル、polkit) をまとめて起動する。
# 以前は最初の機体の ~/.config/systemd/user に手で置いていた。
#
# 実行ファイルは Meridian を有効にしたときに入るパッケージ (desktop.nix) の
# ものを、システムのパス経由で呼ぶ。設定は %h (ホーム) からの相対で指す。
# 本文をそのまま書いている (systemd.user.services は PATH を最小限に固定する
# ので使わない: 部品はセッションから取り込んだ環境で動く)。
let
  bin = "/run/current-system/sw/bin";
  meridian = "%h/.config/hypr/meridian";

  service =
    { description
    , exec
    , after ? "graphical-session.target"
    , type ? "simple"
    , restartSec ? "1"
    , extra ? ""
    }: {
      text = ''
        [Unit]
        Description=${description}
        PartOf=hyprland-meridian.target
        After=${after}

        [Service]
        Type=${type}
        ${extra}ExecStart=${exec}
        Restart=on-failure
        RestartSec=${restartSec}
      '';
    };

  services = {
    awww = service {
      description = "Meridian wallpaper daemon";
      exec = "${bin}/awww-daemon --no-cache --quiet";
    };
    # クロスフェード用の 2 枚目。壁紙を切り替えるスクリプトが必要なときに起動する。
    awww-b = service {
      description = "Meridian wallpaper daemon (fade slot B)";
      exec = "${bin}/awww-daemon --namespace -meridian-b --no-cache --quiet";
    };
    waybar = service {
      description = "Meridian Waybar";
      after = "graphical-session.target hyprland-meridian-awww.service";
      exec = "${bin}/waybar --config ${meridian}/waybar/config.json --style ${meridian}/waybar/style.css";
    };
    swaync = service {
      description = "Meridian notification center";
      type = "dbus";
      extra = "BusName=org.freedesktop.Notifications\n";
      exec = "${bin}/swaync --config ${meridian}/swaync/config.json --style ${meridian}/swaync/style.css";
    };
    fcitx5 = service {
      description = "Fcitx 5 with Mozc for the Hyprland session";
      type = "exec";
      extra = ''
        Environment=GTK_IM_MODULE=fcitx
        Environment=QT_IM_MODULE=fcitx
        Environment=XMODIFIERS=@im=fcitx
        TimeoutStopSec=5
      '';
      exec = "${bin}/fcitx5 --replace";
    };
    cliphist-text = service {
      description = "Meridian text clipboard history";
      exec = "${bin}/wl-paste --type text --watch ${bin}/cliphist store";
    };
    cliphist-image = service {
      description = "Meridian image clipboard history";
      exec = "${bin}/wl-paste --type image --watch ${bin}/cliphist store";
    };
    hypridle = service {
      description = "Meridian idle and lock manager";
      exec = "${bin}/hypridle";
    };
    polkit = service {
      description = "Polkit authentication agent for Meridian";
      restartSec = "2";
      exec = "/run/current-system/sw/libexec/polkit-kde-authentication-agent-1";
    };
    # セッションのスクリプトが、壁紙を復元したあとで個別に起動する。
    wallpaper-watch = service {
      description = "Synchronize Meridian colors with the active fade wallpaper slot";
      after = "hyprland-meridian-awww.service";
      exec = "${meridian}/scripts/watch-wallpaper";
    };
  };

  # ターゲットと一緒に起動するもの。
  wanted = [ "awww" "waybar" "swaync" "fcitx5" "cliphist-text" "cliphist-image" "hypridle" "polkit" ];
in
lib.mkIf config.my.sessions.hyprland.shells.meridian.enable {
  systemd.user.units =
    lib.mapAttrs' (name: unit: lib.nameValuePair "hyprland-meridian-${name}.service" unit) services
    // {
      "hyprland-meridian.target".text = ''
        [Unit]
        Description=Hyprland Meridian session services
        Requires=graphical-session.target
        After=graphical-session.target
        ${lib.concatMapStringsSep "\n" (name: "Wants=hyprland-meridian-${name}.service") wanted}
      '';
    };
}
