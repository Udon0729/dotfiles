{ config, lib, pkgs, ... }:

# capsule プロファイルのロック画面 (~/.config/hypr/capsule/scripts/lock) 用。
lib.mkIf config.my.sessions.hyprland.shells.capsule.enable {
  # ロック画面 qylock (~/.local/share/qylock-trial、Quickshellで動かす) のテーマが
  # import する QML モジュール。システムパッケージには入れず、固定パスだけを公開する。
  # qylock-trial/gc-qt5compat と gc-qtsvg がここを指す (リンクは share/qylock-trial/ にある)。
  environment.etc."qylock/qt5compat".source = pkgs.kdePackages.qt5compat;
  environment.etc."qylock/qtsvg".source = pkgs.kdePackages.qtsvg;
}
