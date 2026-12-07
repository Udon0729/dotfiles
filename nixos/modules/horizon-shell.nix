{ config, lib, pkgs, ... }:

let
  # Horizon rice port: runtime dependencies of the ironbar/walker/mako shell
  # and its helper scripts, kept on PATH for the user services below.
  horizonRuntimePackages = with pkgs; [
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
    glib # gsettings / gdbus for the GTK reload scripts
    hyprland
    awww
    matugen
    libnotify
    xdg-utils
    wireplumber
    playerctl
    wl-clipboard
    grim
    slurp
    satty
    jq
    socat
    pamixer
    pulseaudio
    cava
    imagemagick
    brightnessctl
    python3
    curl
    power-profiles-daemon
    fortune
    xrdb
    xsetroot
    hyprsunset
    bluez
    networkmanager
  ];

  horizonServicePath = horizonRuntimePackages;

  target = "hyprland-horizon.target";
in
{
  config = lib.mkIf config.my.sessions.hyprland.shells.horizon.enable {
    # Horizon rice appearance packages: ghostty terminal, ironbar status bar,
    # walker launcher, mako notifications, wlogout power menu, copyq clipboard
    # manager, matugen wallpaper-driven theming and the Rose Pine cursors.
    environment.systemPackages = with pkgs; [
      ghostty
      ironbar
      walker
      mako
      wlogout
      copyq
      btop
      fastfetch
      yazi
      zathura
      thunar
      matugen
      hyprlock
      hypridle
      hyprpolkitagent
      hyprsunset
      rose-pine-cursor
      rose-pine-hyprcursor
      swaynotificationcenter
      awww
    ];

    fonts.packages = with pkgs; [
      nerd-fonts.sauce-code-pro
      nerd-fonts.jetbrains-mono
      nerd-fonts.fira-code
      nerd-fonts.symbols-only
      cozette
      source-serif # stand-in for "Anthropic Serif Text" (not in nixpkgs)
    ];

    systemd.user.targets.hyprland-horizon = {
      description = "Horizon rice Hyprland session services";
      requires = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      wants = [
        "hyprland-horizon-awww.service"
        "hyprland-horizon-ironbar.service"
        "hyprland-horizon-mako.service"
        "hyprland-horizon-hypridle.service"
        "hyprland-horizon-hyprpolkitagent.service"
        "hyprland-horizon-copyq.service"
      ];
    };

    systemd.user.services.hyprland-horizon-awww = {
      description = "Horizon wallpaper daemon";
      partOf = [ target ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${pkgs.awww}/bin/awww-daemon --quiet";
        Restart = "on-failure";
        RestartSec = 1;
      };
    };

    systemd.user.services.hyprland-horizon-ironbar = {
      description = "Horizon ironbar status bar";
      partOf = [ target ];
      path = horizonServicePath;
      after = [ "graphical-session.target" ];
      environment = {
        GSK_RENDERER = "gl";
        GDK_DISABLE = "vulkan";
      };
      serviceConfig = {
        Type = "simple";
        ExecStart =
          "${pkgs.ironbar}/bin/ironbar -c %h/.config/ironbar/top/config.toml -t %h/.config/ironbar/top/style.css";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };

    systemd.user.services.hyprland-horizon-mako = {
      description = "Horizon mako notification daemon";
      partOf = [ target ];
      path = horizonServicePath;
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${pkgs.mako}/bin/mako";
        Restart = "on-failure";
        RestartSec = 1;
      };
    };

    systemd.user.services.hyprland-horizon-hypridle = {
      description = "Horizon idle and lock manager";
      partOf = [ target ];
      path = horizonServicePath;
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart =
          "${pkgs.hypridle}/bin/hypridle --config %h/.config/hypr/horizon/hypridle.conf";
        Restart = "on-failure";
        RestartSec = 1;
      };
    };

    systemd.user.services.hyprland-horizon-hyprpolkitagent = {
      description = "Horizon polkit authentication agent";
      partOf = [ target ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart =
          "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };

    systemd.user.services.hyprland-horizon-copyq = {
      description = "Horizon CopyQ clipboard manager";
      partOf = [ target ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${pkgs.copyq}/bin/copyq";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };
  };
}
