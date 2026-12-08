{ config, lib, pkgs, codexPkgs, ... }:

let
  sessions = config.my.sessions;
  shells = sessions.hyprland.shells;
in
{
  # ---------------------------------------------------------------------------
  # Nix
  # ---------------------------------------------------------------------------

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  nixpkgs.config.allowUnfree = true;

  # ---------------------------------------------------------------------------
  # Boot loader
  # UEFI + systemd-boot 前提。BIOS/GRUBの機体ではホスト側で上書きする。
  # ---------------------------------------------------------------------------

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };

  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.grub.enable = false;

  # ---------------------------------------------------------------------------
  # Network
  # ---------------------------------------------------------------------------

  networking.networkmanager.enable = true;

  # LocalSendの近距離ファイル共有用ポート。firewallの有効/無効状態は
  # 既存設定を維持し、有効化されている場合だけ受信を許可する。
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];

  # ---------------------------------------------------------------------------
  # Locale / keyboard
  # ---------------------------------------------------------------------------

  time.timeZone = "Asia/Tokyo";

  i18n.defaultLocale = "ja_JP.UTF-8";

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";

    fcitx5.addons = with pkgs; [
      fcitx5-mozc
    ];
  };

  # Plasmaとfcitx5はUS配列を基準にし、JISキーボードだけkeydで変換する
  # (変換は jis-keyboard.nix、対象キーボードは各ホストで指定)。
  console.keyMap = "us";

  services.xserver = {
    enable = true;

    xkb = {
      layout = "us";
      variant = "";
    };
  };

  # ---------------------------------------------------------------------------
  # User
  # mutableUsersの既定値はtrueなので、現在のパスワードは維持される。
  # ---------------------------------------------------------------------------

  users.users.munaoka = {
    isNormalUser = true;
    description = "munaoka";

    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "audio"
      "input"
      "i2c"
    ];
  };

  # DDC/CI access to external monitors over I2C.
  hardware.i2c = {
    enable = true;
    group = "i2c";
  };

  # wheelグループではsudo時にパスワードを要求しない
  security.sudo.wheelNeedsPassword = false;

  # ---------------------------------------------------------------------------
  # Desktop: ログイン画面は共通。セッション (Plasma / Hyprland) は
  # sessions.nix の my.sessions.* でホストごとに選ぶ。
  # ---------------------------------------------------------------------------

  services.displayManager.sddm = {
    enable = true;

    # ログイン画面自体は、まず安定性を優先してX11で動かす。
    wayland.enable = false;
  };

  # ログインマネージャーはSDDMに統一し、greetdへは切り替えない。
  services.greetd.enable = false;

  services.libinput.enable = true;
  programs.dconf.enable = true;

  # GNOME Keyring (Secret Service) と gcr の SSH エージェント。Orca の
  # --password-store=gnome-libsecret (orca.nix) と SSH_AUTH_SOCK が使う。
  # 以前は programs.niri が暗黙に有効にしていたので、ここで明示する。
  services.gnome.gnome-keyring.enable = true;

  # ---------------------------------------------------------------------------
  # Graphics
  # ---------------------------------------------------------------------------

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  # ---------------------------------------------------------------------------
  # Audio
  # ---------------------------------------------------------------------------

  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;

    alsa = {
      enable = true;
      support32Bit = true;
    };

    pulse.enable = true;
  };

  # ---------------------------------------------------------------------------
  # Bluetooth
  # ---------------------------------------------------------------------------

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  services.blueman.enable = true;

  # ---------------------------------------------------------------------------
  # Printing
  # ---------------------------------------------------------------------------

  services.printing.enable = true;

  # ---------------------------------------------------------------------------
  # Applications
  # 必要最低限に留め、Caelestia関連は入れない。
  # セッション専用のものは lib.optionals で、そのセッション (my.sessions.*) を
  # 有効にしたときだけ入れる。
  # ---------------------------------------------------------------------------

  programs.firefox.enable = true;
  programs.nix-ld.enable = true;
  programs.tmux.enable = true;

  environment.systemPackages = with pkgs; [
    git
    gh
    fastfetch

    # かわいいbash環境 (~/.bashrc と ~/.config/starship.toml で設定)
    starship
    blesh
    eza
    bat
    fzf
    zoxide
    krabby   # ランダムなポケモンのドット絵 (pokemon テーマ)
    neovim
    vim
    curl
    wget
    unzip
    zip

    # SpotifyはNixOSの宣言的なシステムパッケージとして導入する。
    spotify

    kitty
    ghostty
    zed-editor

    # ローカルネットワーク上の端末間でファイルを共有するアプリ。
    localsend

    nodejs
    crush
    wl-clipboard
  ]
  ++ lib.optionals sessions.hyprland.enable [
    # Hyprlandで、ドラッグ配置した出力設定を monitors.lua へ保存するGUI。
    # Plasma/KScreenの設定には干渉しない。
    nwg-displays
  ]
  ++ lib.optionals shells.meridian.enable [
    # Hyprland専用のMeridianシェル。起動はHyprlandセッションに限定し、
    # Plasmaのシェル・壁紙・入力メソッド設定は変更しない。
    waybar
    rofi
    swaynotificationcenter
    awww
    matugen
    wlogout
    hyprlock
    hypridle
    grim
    slurp
    swappy
    cliphist
    playerctl
    brightnessctl
  ]
  ++ [
    # 外部モニターの輝度 (DDC/CI)。上の hardware.i2c と対で、
    # ~/.local/bin/monitor-brightness と Ukishima も使うので共通にする。
    ddcutil
  ]
  ++ lib.optionals shells.meridian.enable [
    pavucontrol
    networkmanagerapplet
    libnotify
    imagemagick
    kdePackages.polkit-kde-agent-1
  ]
  ++ [
    # ローカルのexeインストーラーやSteamライブラリをまとめて管理するランチャー。
    # Wineランナーはlutris自身が管理する。
    lutris

    pciutils
    usbutils
    keyd
    # Codexだけは専用のnixpkgs inputから取得し、基幹システムを更新せず最新版へ追従する。
    codexPkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.codex
    # Antigravity CLI (agy) も同じ最新nixpkgsから取得。unfreeのため allowUnfree 付きでimportする。
    (import codexPkgs {
      system = pkgs.stdenv.hostPlatform.system;
      config.allowUnfree = true;
    }).antigravity-cli

    uv

    # Plasma 6 で Qt プラグインを確実に見つけられるようにラップする。
    ((vivaldi.override {
      proprietaryCodecs = true;
    }).overrideAttrs (oldAttrs: {
      dontWrapQtApps = false;
      dontPatchELF = true;
      nativeBuildInputs =
        oldAttrs.nativeBuildInputs ++ [ pkgs.kdePackages.wrapQtAppsHook ];
    }))
  ];

  # ---------------------------------------------------------------------------
  # Fonts
  # ---------------------------------------------------------------------------

  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    nerd-fonts.jetbrains-mono
  ];

}