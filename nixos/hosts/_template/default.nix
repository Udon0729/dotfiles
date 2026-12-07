# 新しいホストのひな形(デスクトップのみ)。手順は README の「新しいPCを追加する」。
#
#   1. このディレクトリを hosts/<ホスト名>/ としてコピーする
#   2. 新しいPC上で生成した hardware-configuration.nix を同じ場所に置く
#   3. 下の値を埋め、flake.nix の hosts に <ホスト名> を足す
{
  imports = [
    ../../modules
    ./hardware-configuration.nix

    # オプトイン: Tailscale SSH + wayvnc/Sunshine の受け側 + Hyprland自動ログイン。
    # 自宅LAN(192.168.11.0/24)前提の値を含むので、使う前に中身を確認する。
    # ../../modules/remote-desktop.nix
  ];

  networking.hostName = "CHANGE-ME";

  # JISキーボードを繋ぐ場合だけ指定する(`sudo keyd monitor` で確認)。
  # my.jisKeyboardIds = [ "xxxx:xxxx:xxxxxxxx" ];

  # 高解像度モニターでSteamのUIが小さい場合だけ指定する。
  # my.steamDesktopScaling = "1.5";

  # インストールに使ったNixOSのバージョン(生成された configuration.nix の値)。
  system.stateVersion = "CHANGE-ME";
}
