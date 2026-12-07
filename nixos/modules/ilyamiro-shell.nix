{ config, lib, pkgs, ... }:

let
  # The upstream shell previews video wallpapers with QtMultimedia.  Extend the
  # pinned Quickshell wrapper with only that QML/plugin path.
  quickshellIlyamiro = pkgs.symlinkJoin {
    name = "quickshell-ilyamiro-${pkgs.quickshell.version}";
    paths = [ pkgs.quickshell ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for program in quickshell qs; do
        wrapProgram "$out/bin/$program" \
          --prefix NIXPKGS_QT6_QML_IMPORT_PATH : \
            "${pkgs.qt6.qtmultimedia}/${pkgs.qt6.qtbase.qtQmlPrefix}" \
          --prefix QT_PLUGIN_PATH : \
            "${pkgs.qt6.qtmultimedia}/lib/qt-6/plugins"
      done
    '';
  };

  # Quickshell launches these tools from QML Process objects and helper
  # scripts.  Keep the service independent from the interactive shell PATH.
  quickshellRuntimePackages = with pkgs; [
    bash
    coreutils
    findutils
    gawk
    gnugrep
    gnused
    procps
    util-linux
    systemd
    dbus
    hyprland
    awww
    matugen
    rofi
    swaynotificationcenter
    wlogout
    hyprlock
    hypridle
    hyprsunset
    kdePackages.kdialog
    libnotify
    xdg-utils
    nwg-displays
    networkmanager
    bluez
    wireplumber
    easyeffects
    brightnessctl
    playerctl
    wl-clipboard
    cliphist
    grim
    slurp
    inotify-tools
    jq
    socat
    pamixer
    pulseaudio
    cava
    ffmpeg
    imagemagick
    satty
    zbar
    fd
    acpi
    iw
    lm_sensors
    bc
    file
    python3
    mpvpaper
    swayosd
    curl
    gpu-screen-recorder
    power-profiles-daemon
    iproute2
    iputils
    pciutils
  ];

  quickshellServicePath = [ quickshellIlyamiro ] ++ quickshellRuntimePackages;

  # Ukishima's launcher executes desktop entries by their command name. Include
  # every declared system package only for the launcher service, so applications
  # such as Firefox, Kitty, Spotify, and Zed resolve without broadening the
  # PATH of the other compositor helper services.
  quickshellLauncherPath = quickshellServicePath ++ config.environment.systemPackages;

  target = "hyprland-ilyamiro.target";
  capsuleTarget = "hyprland-capsule.target";

  shells = config.my.sessions.hyprland.shells;
in
{
  config = lib.mkMerge [
    # capsule(Ukishima) と ilyamiro が共有する Quickshell 基盤。
    (lib.mkIf (shells.capsule.enable || shells.ilyamiro.enable) {
      # Hyprland-only runtime dependencies selected from the reviewed repository.
      # Existing Plasma, browser, portal, audio-service, and input-method settings
      # are intentionally not changed here.
      environment.systemPackages = [
        quickshellIlyamiro
        pkgs.qt6.qtmultimedia
      ] ++ quickshellRuntimePackages;

      fonts.packages = with pkgs; [
        inter
        nerd-fonts.iosevka
      ];

      # Quickshell's WlSessionLock authenticates through this dedicated PAM stack.
      security.pam.services.quickshell = { };
    })

    (lib.mkIf shells.capsule.enable {
      systemd.user.targets.hyprland-capsule = {
        description = "Capsule Quickshell session services";
        requires = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        wants = [
          "hyprland-capsule-awww.service"
          "hyprland-capsule-quickshell.service"
          "hyprland-capsule-fcitx5.service"
          "hyprland-capsule-cliphist-text.service"
          "hyprland-capsule-cliphist-image.service"
          "hyprland-capsule-hypridle.service"
          "hyprland-capsule-polkit.service"
        ];
      };

      systemd.user.services.hyprland-capsule-awww = {
        description = "Capsule wallpaper daemon";
        partOf = [ capsuleTarget ];
        path = [ pkgs.awww ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${pkgs.awww}/bin/awww-daemon --quiet";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };

      systemd.user.services.hyprland-capsule-quickshell = {
        description = "Pinned Ukishima Dynamic Island shell";
        partOf = [ capsuleTarget ];
        path = quickshellLauncherPath;
        after = [
          "graphical-session.target"
          "hyprland-capsule-awww.service"
        ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${quickshellIlyamiro}/bin/quickshell -p %h/.local/share/quickshell/ukishima/shell.qml";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      systemd.user.services.hyprland-capsule-fcitx5 = {
        description = "Fcitx 5 with Mozc for the Capsule Hyprland profile";
        partOf = [ capsuleTarget ];
        after = [ "graphical-session.target" ];
        environment = {
          GTK_IM_MODULE = "fcitx";
          QT_IM_MODULE = "fcitx";
          XMODIFIERS = "@im=fcitx";
        };
        serviceConfig = {
          Type = "exec";
          ExecStart = "${config.i18n.inputMethod.package}/bin/fcitx5 --replace";
          Restart = "on-failure";
          RestartSec = 1;
          TimeoutStopSec = 5;
        };
      };

      systemd.user.services.hyprland-capsule-cliphist-text = {
        description = "Capsule text clipboard history";
        partOf = [ capsuleTarget ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.wl-clipboard}/bin/wl-paste --type text --watch ${pkgs.cliphist}/bin/cliphist store";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };

      systemd.user.services.hyprland-capsule-cliphist-image = {
        description = "Capsule image clipboard history";
        partOf = [ capsuleTarget ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.wl-clipboard}/bin/wl-paste --type image --watch ${pkgs.cliphist}/bin/cliphist store";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };

      systemd.user.services.hyprland-capsule-hypridle = {
        description = "Capsule idle and lock manager";
        partOf = [ capsuleTarget ];
        path = quickshellServicePath;
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.hypridle}/bin/hypridle --config %h/.config/hypr/capsule/hypridle.conf";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };

      systemd.user.services.hyprland-capsule-polkit = {
        description = "Polkit agent for the Capsule Hyprland profile";
        partOf = [ capsuleTarget ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      systemd.user.services.hyprland-capsule-swaync = {
        description = "Capsule notification center";
        partOf = [ capsuleTarget ];
        path = quickshellServicePath;
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.swaynotificationcenter}/bin/swaync --skip-system-css --config %h/.config/hypr/capsule/swaync/config.json --style %h/.config/hypr/capsule/swaync/style.css";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      systemd.user.services.hyprland-capsule-swayosd = {
        description = "SwayOSD for the Capsule Hyprland profile";
        partOf = [ capsuleTarget ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${pkgs.swayosd}/bin/swayosd-server";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };
    })

    (lib.mkIf shells.ilyamiro.enable {
      systemd.user.targets.hyprland-ilyamiro = {
        description = "Audited Ilyamiro Quickshell session services";
        requires = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        wants = [
          "hyprland-ilyamiro-awww.service"
          "hyprland-ilyamiro-easyeffects.service"
          "hyprland-ilyamiro-quickshell.service"
          "hyprland-ilyamiro-fcitx5.service"
          "hyprland-ilyamiro-cliphist-text.service"
          "hyprland-ilyamiro-cliphist-image.service"
          "hyprland-ilyamiro-hypridle.service"
          "hyprland-ilyamiro-polkit.service"
          "hyprland-ilyamiro-swayosd.service"
        ];
      };

      systemd.user.services.hyprland-ilyamiro-awww = {
        description = "Ilyamiro wallpaper daemon";
        partOf = [ target ];
        # awww-daemon restores cached output images by invoking the awww client.
        path = [ pkgs.awww ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${pkgs.awww}/bin/awww-daemon --quiet";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };

      systemd.user.services.hyprland-ilyamiro-easyeffects = {
        description = "EasyEffects output DSP for the Ilyamiro Hyprland session";
        partOf = [ target ];
        path = quickshellServicePath;
        after = [
          "graphical-session.target"
          "pipewire.service"
          "pipewire-pulse.service"
          "wireplumber.service"
        ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${pkgs.easyeffects}/bin/easyeffects --service-mode";
          # Create/load the shell's 10-band preset after EasyEffects opens its
          # local control socket. The script remains usable for other MPRIS apps.
          ExecStartPost =
            "${pkgs.bash}/bin/bash %h/.config/hypr/scripts/quickshell/music/equalizer.sh bootstrap";
          ExecStopPost =
            "${pkgs.bash}/bin/bash %h/.config/hypr/scripts/quickshell/music/equalizer.sh restore";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      systemd.user.services.hyprland-ilyamiro-quickshell = {
        description = "Ilyamiro Quickshell desktop shell";
        partOf = [ target ];
        path = quickshellServicePath;
        after = [
          "graphical-session.target"
          "hyprland-ilyamiro-awww.service"
        ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${quickshellIlyamiro}/bin/quickshell -p %h/.config/hypr/scripts/quickshell/Shell.qml";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      systemd.user.services.hyprland-ilyamiro-fcitx5 = {
        description = "Fcitx 5 with Mozc for the Ilyamiro Hyprland profile";
        partOf = [ target ];
        after = [ "graphical-session.target" ];
        environment = {
          GTK_IM_MODULE = "fcitx";
          QT_IM_MODULE = "fcitx";
          XMODIFIERS = "@im=fcitx";
        };
        serviceConfig = {
          Type = "exec";
          # Use the NixOS input-method wrapper so configured addons such as Mozc
          # are on Fcitx's addon search path.
          ExecStart =
            "${config.i18n.inputMethod.package}/bin/fcitx5 --replace";
          Restart = "on-failure";
          RestartSec = 1;
          TimeoutStopSec = 5;
        };
      };

      systemd.user.services.hyprland-ilyamiro-cliphist-text = {
        description = "Ilyamiro text clipboard history";
        partOf = [ target ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.wl-clipboard}/bin/wl-paste --type text --watch ${pkgs.cliphist}/bin/cliphist store";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };

      systemd.user.services.hyprland-ilyamiro-cliphist-image = {
        description = "Ilyamiro image clipboard history";
        partOf = [ target ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.wl-clipboard}/bin/wl-paste --type image --watch ${pkgs.cliphist}/bin/cliphist store";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };

      systemd.user.services.hyprland-ilyamiro-hypridle = {
        description = "Ilyamiro idle and lock manager";
        partOf = [ target ];
        path = quickshellServicePath;
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.hypridle}/bin/hypridle --config %h/.config/hypr/ilyamiro/hypridle.conf";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };

      systemd.user.services.hyprland-ilyamiro-polkit = {
        description = "Polkit agent for the Ilyamiro Hyprland profile";
        partOf = [ target ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart =
            "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      systemd.user.services.hyprland-ilyamiro-swayosd = {
        description = "SwayOSD for the Ilyamiro Hyprland profile";
        partOf = [ target ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${pkgs.swayosd}/bin/swayosd-server";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };
    })
  ];
}
