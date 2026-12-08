{ lib, ... }:

# どの機体にも引き継ぐ、デスクトップの既定の選択。
# ここにあるものは新しい機体でも何も書かずに有効になる。外したい機体だけ
# hosts/<名前>/default.nix で `my.sessions.plasma.enable = false;` のように上書きする。
#
# リモートデスクトップの受け側 (remote-desktop.nix) も既定で有効になる。
#
# ここに置かないもの (その機体のハードウェアや役割そのものなので hosts/<名前>/ に置く):
# カーネルパラメーター、CPU に合わせた性能調整、ホームサーバー (1台だけが担う役割で、
# その機体の Tailscale アドレスに結び付いている)。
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

  # 自宅LAN。VNC / Sunshine をこの範囲に公開する。
  my.lanSubnet = lib.mkDefault "192.168.11.0/24";

  # JISキーボード (USB-PS/2 変換アダプター)。つながっていない機体では何も起きない。
  my.jisKeyboardIds = lib.mkDefault [ "0b39:0001:e4fc7fc2" ];

  # Steam の UI 倍率。
  my.steamDesktopScaling = lib.mkDefault "1.5";
}
