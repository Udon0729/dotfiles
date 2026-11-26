{ config, pkgs, noctalia, codexPkgs, ...}:

let
  # Hyprspace still reads the removed Hyprlang gesture options when used with
  # Hyprland's 0.55 Lua configuration. Keep keyboard and mouse overview use,
  # but compile out that unsafe gesture path until upstream migrates to the
  # v2 config API. The package otherwise comes from the pinned Nixpkgs and is
  # built against this system's exact Hyprland 0.55.4 package.
  hyprspaceLuaSafe = pkgs.hyprlandPlugins.hyprspace.overrideAttrs (oldAttrs: {
    postPatch = (oldAttrs.postPatch or "") + ''
      substituteInPlace src/main.cpp \
        --replace-fail \
          "bool Config::disableGestures = false;" \
          "bool Config::disableGestures = true;"
    '';
  });

  # Niri 26.04の直後に上流へ入った出力別max-bpc機能だけを
  # 公式コミットからバックポートする。開発版全体への更新は行わない。
  niriMaxBpc = pkgs.niri.overrideAttrs (oldAttrs: {
    # 上流コミット適用後のリリースビルド完了までは確認済み。
    # Nixの全テスト再コンパイルは実機設定と無関係なため省略する。
    doCheck = false;
    patches = (oldAttrs.patches or [ ]) ++ [
      (pkgs.fetchpatch {
        url = "https://github.com/niri-wm/niri/commit/c5253968b4b2d9fc599c1636b0e295ff32aab52b.patch";
        hash = "sha256-MqKHH/n45kJpiCQBwo2Sb3J9joSP9L4GO6XEvM/OPYA=";
      })
    ];
  });

  # nwg-displaysのNiri出力では10-bitチェック状態が保存されないため、
  # OFFならmax-bpc 8、ONならmax-bpc 10としてmonitor.kdlへ書き出す。
  nwgDisplaysNiriBpc = pkgs.nwg-displays.overrideAttrs (oldAttrs: {
    patches = (oldAttrs.patches or [ ]) ++ [
      ./patches/nwg-displays-niri-max-bpc.patch
    ];
  });

  # Steamの実行ファイルをラップし、アプリランチャーと端末の両方で
  # XWaylandの低解像度を避ける倍率を自動付与する。
  steamScaled = pkgs.steam.overrideAttrs (oldAttrs: {
    nativeBuildInputs = (oldAttrs.nativeBuildInputs or [ ]) ++ [
      pkgs.makeWrapper
    ];
    buildCommand = (oldAttrs.buildCommand or "") + ''
      rm "$out/bin/steam"
      makeWrapper ${pkgs.steam}/bin/steam "$out/bin/steam" \
        --add-flags "-forcedesktopscaling 1.5"
    '';
  });
in
{
  imports = [
    ./hardware-configuration.nix
    ./ilyamiro-shell.nix
    ./performance.nix
    ./games.nix
    ./remote-desktop.nix
    ./computer-use.nix
    ./homeserver.nix
  ];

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
  # このPCはUEFI + systemd-bootであることをbootctlで確認済み。
  # ---------------------------------------------------------------------------

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };

  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.grub.enable = false;

  # Renoir(APU)はVRAMが1GBしかなく、埋まるとDellの4K@120Hz出力の走査バッファがGTT(システムメモリ)に
  # 置かれ、表示がシステムメモリから直接読まれる(scatter-gather display)。読み出しが間に合わないと
  # 画面が一瞬暗転するので、走査バッファを常にVRAMに置かせる。
  # 確認: sudo cat /sys/kernel/debug/dri/1/amdgpu_dm_dtn_log の HUBP addr_hi が f4h(VRAM)のまま、0h(GTT)にならないこと。
  boot.kernelParams = [ "amdgpu.sg_display=0" ];

  # ---------------------------------------------------------------------------
  # Network
  # ---------------------------------------------------------------------------

  networking.hostName = "nixos";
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

  # Plasmaとfcitx5はUS配列を基準にし、JISキーボードだけkeydで変換する。
  console.keyMap = "us";

  services.xserver = {
    enable = true;

    xkb = {
      layout = "us";
      variant = "";
    };
  };

  services.keyd = {
    enable = true;

    keyboards.jis = {
      # 現在接続中のUSB-PS/2変換アダプターをJISキーボードとして扱う。
      ids = [ "0b39:0001:e4fc7fc2" ];

      settings.global.default_layout = "jp";

      extraConfig = ''
        ${builtins.readFile "${pkgs.keyd}/share/keyd/layouts/jp"}

        [jp]
        # JISの半角/全角キーでfcitx5を切り替える。
        grave = C-space

        # JIS固有の「ろ」「￥」キーをUS基準の出力へ変換する。
        ro = \
        yen = \

        [jp_shift]
        ro = _
        yen = |
      '';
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
  # Desktop: Plasma 6を常設の退避先として維持し、追加セッションを段階導入する。
  # ---------------------------------------------------------------------------

  services.desktopManager.plasma6.enable = true;

  services.displayManager.sddm = {
    enable = true;

    # ログイン画面自体は、まず安定性を優先してX11で動かす。
    wayland.enable = false;
  };

  # 追加コンポジタの導入後も、SDDMの既定選択はPlasmaに固定する。
  services.displayManager.defaultSession = "plasma";

  # ログインマネージャーはSDDMに統一し、greetdへは切り替えない。
  services.greetd.enable = false;

  # 第1段階: Niriを独立したWaylandセッションとして追加する。
  # PlasmaやSDDMを置き換えず、Nautilusも自動導入しない。
  programs.niri = {
    enable = true;
    useNautilus = false;
    package = niriMaxBpc;
  };

  # 第12段階: HyprlandをSDDMの独立セッションとして追加する。
  # 初回切り分けではUWSMを挟まず、SDDMやPlasmaの起動経路を変更しない。
  programs.hyprland = {
    enable = true;
    withUWSM = false;
    xwayland.enable = true;
  };

  # 第23段階: Hyprland専用のOverviewプラグイン。固定パスだけを公開し、
  # Plasma、Niri、SDDMやユーザーのHyprpm状態には干渉させない。
  environment.etc."hyprland/plugins/libhyprspace.so".source =
    "${hyprspaceLuaSafe}/lib/libhyprspace.so";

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
  # ---------------------------------------------------------------------------

  programs.firefox.enable = true;
  programs.nix-ld.enable = true;
  programs.tmux.enable = true;

  # Steam本体、必要なudevルール、実行に必要な依存関係を宣言的に導入する。
  # Steam側のUI倍率を指定する。XWaylandの描画面の高解像度化は
  # ~/.config/hypr/hyprland.lua の xwayland.force_zero_scaling で行う。
  programs.steam = {
    enable = true;
    package = steamScaled;
  };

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
    # Niri限定の壁紙連動アプリテーマ。Plasmaは従来のBreeze設定を使う。
    adw-gtk3
    qt6Packages.qt6ct

    # Niri上でX11アプリを動かす互換レイヤーと、最小ランチャー。
    xwayland-satellite
    fuzzel
    wl-clipboard

    # NiriとHyprlandで、ドラッグ配置した出力設定を各コンポジター専用
    # ファイルへ保存するGUI。Plasma/KScreenの設定には干渉しない。
    nwgDisplaysNiriBpc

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
    ddcutil
    pavucontrol
    networkmanagerapplet
    libnotify
    imagemagick
    kdePackages.polkit-kde-agent-1

    # ローカルのexeインストーラーやSteamライブラリをまとめて管理するランチャー。
    # Wineランナーはlutris自身が管理する。
    lutris

    # 第11段階: Niriの標準ポータル経由で使う画面録画バックエンド。
    # KMS用の特権ラッパーは有効化せず、通常パッケージだけを導入する。
    gpu-screen-recorder

    # 第2段階: Niriセッションからのみ起動するNoctalia v5シェル。
    noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default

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

  # ---------------------------------------------------------------------------
  # System version
  # 現在の構成で使用していた値を維持する。
  # ---------------------------------------------------------------------------

  system.stateVersion = "26.05";
}
