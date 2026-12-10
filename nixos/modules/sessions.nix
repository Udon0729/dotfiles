{ config, lib, pkgs, ... }:

# デスクトップセッションと、Hyprland 上で動かすシェルをホストごとに選ぶ。
# 既定の選択は defaults.nix にある。機体ごとに hosts/<名前>/default.nix で変える:
#
#   my.sessions.hyprland.enable = true;
#   my.sessions.hyprland.shells.capsule.enable = true;
#
# セッション専用のパッケージ・サービスは、そのセッションを有効にしたときだけ入る。
# ここではコンポジター本体を、desktop.nix では専用のシステムパッケージを、
# ilyamiro-shell.nix / horizon-shell.nix / qylock.nix ではシェルごとのサービスを扱う。
let
  cfg = config.my.sessions;
  shells = cfg.hyprland.shells;

  # SDDM のセッション名 (plasma.desktop / hyprland.desktop)。
  # 並び順は my.sessions.default を指定しないときの優先順 (Hyprland が先)。
  enabledSessions =
    lib.optional cfg.hyprland.enable "hyprland"
    ++ lib.optional cfg.plasma.enable "plasma";

  enabledShells = lib.attrNames (lib.filterAttrs (_: shell: shell.enable) shells);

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
in
{
  options.my.sessions = {
    plasma.enable = lib.mkEnableOption "Plasma 6 セッション";

    hyprland = {
      enable = lib.mkEnableOption "Hyprland セッション (hyprspace プラグイン込み)";

      # ~/.config/hypr/shell_profile.lua が選ぶプロファイルに対応する。
      # 複数を有効にしておけば、再構築なしでプロファイルを切り替えられる。
      shells = {
        capsule.enable = lib.mkEnableOption ''
          capsule プロファイル (Ukishima シェル、Quickshell) と qylock のロック画面
        '';
        ilyamiro.enable = lib.mkEnableOption "ilyamiro プロファイル (Quickshell)";
        meridian.enable = lib.mkEnableOption "Meridian プロファイル (waybar / rofi / swaync)";
        horizon.enable = lib.mkEnableOption "Horizon rice (ironbar / walker / mako)";
      };
    };

    default = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum [ "plasma" "hyprland" ]);
      default = null;
      example = "hyprland";
      description = ''
        SDDM が既定で選ぶセッション。null なら Hyprland を有効にしていれば
        hyprland、そうでなければ plasma になる。
      '';
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = enabledSessions != [ ];
          message = "my.sessions: plasma か hyprland の少なくとも一方を有効にしてください。";
        }
        {
          assertion = cfg.default == null || lib.elem cfg.default enabledSessions;
          message = "my.sessions.default = \"${toString cfg.default}\" ですが、そのセッションは有効になっていません。";
        }
        {
          assertion = enabledShells == [ ] || cfg.hyprland.enable;
          message = "my.sessions.hyprland.shells.{${lib.concatStringsSep "," enabledShells}} は my.sessions.hyprland.enable = true が前提です。";
        }
      ];

      # SDDMの既定選択。my.sessions.default を書いていない機体では
      # Hyprland (無効なら Plasma) になる。
      services.displayManager.defaultSession = lib.mkIf (enabledSessions != [ ]) (
        if cfg.default != null then cfg.default else lib.head enabledSessions
      );
    }

    # Plasma 6: 常設の退避先。
    (lib.mkIf cfg.plasma.enable {
      services.desktopManager.plasma6.enable = true;
    })

    (lib.mkIf cfg.hyprland.enable {
      # 第12段階: HyprlandをSDDMの独立セッションとして追加する。
      # 初回切り分けではUWSMを挟まず、SDDMやPlasmaの起動経路を変更しない。
      programs.hyprland = {
        enable = true;
        withUWSM = false;
        xwayland.enable = true;
      };
      # セッションの定義 (hyprland.desktop) をシステムのパスにも出す。
      # Plasma を入れないホストでは、これが無いと sw/share/wayland-sessions が作られない。
      environment.pathsToLink = [ "/share/wayland-sessions" ];

      # 第23段階: Hyprland専用のOverviewプラグイン。固定パスだけを公開し、
      # Plasma、SDDMやユーザーのHyprpm状態には干渉させない。
      environment.etc."hyprland/plugins/libhyprspace.so".source =
        "${hyprspaceLuaSafe}/lib/libhyprspace.so";
    })
  ];
}
