{ config, lib, pkgs, ... }:

let
  scaling = config.my.steamDesktopScaling;

  # Steamの実行ファイルをラップし、アプリランチャーと端末の両方で
  # XWaylandの低解像度を避ける倍率を自動付与する。
  steamScaled = pkgs.steam.overrideAttrs (oldAttrs: {
    nativeBuildInputs = (oldAttrs.nativeBuildInputs or [ ]) ++ [
      pkgs.makeWrapper
    ];
    buildCommand = (oldAttrs.buildCommand or "") + ''
      rm "$out/bin/steam"
      makeWrapper ${pkgs.steam}/bin/steam "$out/bin/steam" \
        --add-flags "-forcedesktopscaling ${scaling}"
    '';
  });
in
{
  options.my.steamDesktopScaling = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "1.5";
    description = ''
      SteamのUI倍率(-forcedesktopscaling)。高解像度モニターの機体で指定する。
      nullなら素のSteamを使う。
    '';
  };

  # Steam本体、必要なudevルール、実行に必要な依存関係を宣言的に導入する。
  # XWaylandの描画面の高解像度化は ~/.config/hypr/hyprland.lua の
  # xwayland.force_zero_scaling で行う。
  config.programs.steam = {
    enable = true;
    package = lib.mkIf (scaling != null) steamScaled;
  };
}
