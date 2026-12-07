# 新しいホストのひな形(デスクトップのみ)。手順は README の「新しいPCを追加する」。
#
#   1. このディレクトリを hosts/<ホスト名>/ としてコピーする
#   2. 新しいPC上で生成した hardware-configuration.nix を同じ場所に置く
#   3. 下の値を埋め、flake.nix の hosts に <ホスト名> を足す
{
  imports = [
    ../../modules
    ./hardware-configuration.nix

    # オプトイン: このPCをリモートデスクトップの受け側にする
    # (wayvnc + Sunshine + SDDMからHyprlandへの自動ログイン)。
    # Sunshineは vaapi + /dev/dri/renderD128 前提なので、GPU構成が違えば調整する。
    # ../../modules/remote-desktop.nix
  ];

  networking.hostName = "CHANGE-ME";

  # 使うセッションとシェルだけを有効にする (modules/sessions.nix)。
  # 選ばなかったセッションのパッケージやサービスは入らない。
  my.sessions.hyprland = {
    enable = true;
    shells.capsule.enable = true; # Ukishima。shell_profile.lua の既定
    # shells.ilyamiro.enable = true;
    # shells.meridian.enable = true;
    # shells.horizon.enable = true;
  };
  # my.sessions.plasma.enable = true; # Plasma 6
  # my.sessions.niri.enable = true;   # Niri + Noctalia
  # my.sessions.default = "hyprland"; # SDDMの既定。未指定なら plasma、hyprland、niri の順

  # Tailscale SSHは共通で有効。初回だけ `sudo tailscale up` でログインする。

  # 自宅LANにサービスを公開する場合だけ指定する(remote-desktop.nix などが使う)。
  # my.lanSubnet = "192.168.11.0/24";

  # JISキーボードを繋ぐ場合だけ指定する(`sudo keyd monitor` で確認)。
  # my.jisKeyboardIds = [ "xxxx:xxxx:xxxxxxxx" ];

  # 高解像度モニターでSteamのUIが小さい場合だけ指定する。
  # my.steamDesktopScaling = "1.5";

  # インストールに使ったNixOSのバージョン(生成された configuration.nix の値)。
  system.stateVersion = "CHANGE-ME";
}
