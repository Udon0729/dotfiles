# ホスト: nixos — Ryzen 3 4300U (Renoir) のミニPC。Dell 4K@120Hz + 1024x600。
# 常時稼働のホームサーバーとリモートデスクトップの受け側も兼ねる。
{
  imports = [
    ../../modules
    ./hardware-configuration.nix
    ./performance.nix
    ../../modules/remote-desktop.nix
    ./homeserver.nix
  ];

  networking.hostName = "nixos";

  # このPCのユーザーと、このリポジトリの置き場所 (modules/user.nix)。
  my.user.name = "munaoka";
  my.dotfiles.path = "/home/munaoka/dotfiles";

  # セッション: Plasma(SDDMの既定・退避先)と Hyprland。
  # Hyprlandのシェルは capsule(Ukishima) を常用し、ilyamiro と Meridian も切り替えて使う。
  my.sessions = {
    plasma.enable = true;
    hyprland = {
      enable = true;
      shells = {
        capsule.enable = true;
        ilyamiro.enable = true;
        meridian.enable = true;
      };
    };
  };

  # Renoir(APU)はVRAMが1GBしかなく、埋まるとDellの4K@120Hz出力の走査バッファがGTT(システムメモリ)に
  # 置かれ、表示がシステムメモリから直接読まれる(scatter-gather display)。読み出しが間に合わないと
  # 画面が一瞬暗転するので、走査バッファを常にVRAMに置かせる。
  # 確認: sudo cat /sys/kernel/debug/dri/1/amdgpu_dm_dtn_log の HUBP addr_hi が f4h(VRAM)のまま、0h(GTT)にならないこと。
  boot.kernelParams = [ "amdgpu.sg_display=0" ];

  # 自宅LAN。VNC/Sunshine/DNSをこの範囲に公開する。
  my.lanSubnet = "192.168.11.0/24";

  # 現在接続中のUSB-PS/2変換アダプターをJISキーボードとして扱う。
  my.jisKeyboardIds = [ "0b39:0001:e4fc7fc2" ];

  # 4Kモニター向けのSteam UI倍率。
  my.steamDesktopScaling = "1.5";

  # このホストを最初にインストールしたときの値。更新しても変えない。
  system.stateVersion = "26.05";
}
