{ config, lib, pkgs, noctalia, codexPkgs, ... }:

let
  sessions = config.my.sessions;
  shells = sessions.hyprland.shells;

  # nwg-displaysのNiri出力では10-bitチェック状態が保存されないため、
  # OFFならmax-bpc 8、ONならmax-bpc 10としてmonitor.kdlへ書き出す。
  nwgDisplaysNiriBpc = pkgs.nwg-displays.overrideAttrs (oldAttrs: {
    patches = (oldAttrs.patches or [ ]) ++ [
      ../patches/nwg-displays-niri-max-bpc.patch
    ];
  });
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
  # Desktop: ログイン画面は共通。セッション (Plasma / Hyprland / Niri) は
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
  ]
  ++ lib.optionals sessions.niri.enable [
    # Niri限定の壁紙連動アプリテーマ。Plasmaは従来のBreeze設定を使う。
    adw-gtk3
    qt6Packages.qt6ct

    # Niri上でX11アプリを動かす互換レイヤーと、最小ランチャー。
    xwayland-satellite
    fuzzel
  ]
  ++ [
    wl-clipboard
  ]
  ++ lib.optionals (sessions.niri.enable || sessions.hyprland.enable) [
    # NiriとHyprlandで、ドラッグ配置した出力設定を各コンポジター専用
    # ファイルへ保存するGUI。Plasma/KScreenの設定には干渉しない。
    # Niri用のパッチはNiriを有効にしたホストでだけ当てる。
    (if sessions.niri.enable then nwgDisplaysNiriBpc else nwg-displays)
  ]
  ++ lib.optionals shells.meridian.enable [
    # Hyprland専用のMeridianシェル。起動はHyprlandセッションに限定し、
    # PlasmaとNiriのシェル・壁紙・入力メソッド設定は変更しない。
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
  ]
  ++ lib.optionals sessions.niri.enable [
    # 第11段階: Niriの標準ポータル経由で使う画面録画バックエンド。
    # KMS用の特権ラッパーは有効化せず、通常パッケージだけを導入する。
    gpu-screen-recorder

    # 第2段階: Niriセッションからのみ起動するNoctalia v5シェル。
    # Niriを選ばないホストでは noctalia 入力は評価も取得もされない。
    noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default
  ]
  ++ [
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