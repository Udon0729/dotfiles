{ lib, ... }:

# どの機体にも引き継ぐ、デスクトップの既定の選択。
# ここにあるものは新しい機体でも何も書かずに有効になる。外したい機体だけ
# hosts/<名前>/default.nix で `my.sessions.plasma.enable = false;` のように上書きする。
#
# ここに置かないもの (その機体のハードウェアや役割に結び付くので hosts/<名前>/ に置く):
# カーネルパラメーターや性能調整、JISキーボードのID、SteamのUI倍率、自宅LANの範囲、
# リモートデスクトップの受け側 (remote-desktop.nix)、ホームサーバー。
{
  my.sessions = {
    plasma.enable = lib.mkDefault true;
    hyprland = {
      enable = lib.mkDefault true;
      shells = {
        capsule.enable = lib.mkDefault true;
        ilyamiro.enable = lib.mkDefault true;
        meridian.enable = lib.mkDefault true;
      };
    };
  };
}
