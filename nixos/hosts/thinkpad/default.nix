# 新しいホストのひな形 (デスクトップのみ)。
#
# install.sh がこれを hosts/<ホスト名>/ へ写し、その PC のホスト名、実行した
# ユーザー、リポジトリの置き場所、インストール時のバージョンを書き込み、
# hardware-configuration.nix をその場で生成して並べる。flake.nix は
# hosts/ の下のディレクトリをそのままホストとして扱うので、ほかに書き足す
# 場所は無い。
{
  imports = [
    ../../modules
    ./hardware-configuration.nix

    # オプトイン: このPCをリモートデスクトップの受け側にする
    # (wayvnc + Sunshine + SDDMからHyprlandへの自動ログイン)。
    # Sunshineは vaapi + /dev/dri/renderD128 前提なので、GPU構成が違えば調整する。
    # ../../modules/remote-desktop.nix
  ];

  networking.hostName = "thinkpad";

  # このPCのユーザーと、このリポジトリの置き場所 (modules/user.nix)。
  my.user.name = "munaoka";
  my.dotfiles.path = "/home/munaoka/dotfiles";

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
  # my.sessions.default = "hyprland"; # SDDMの既定。未指定なら Plasma があれば plasma

  # Tailscale SSHは共通で有効。初回だけ `sudo tailscale up` でログインする。

  # 自宅LANにサービスを公開する場合だけ指定する(remote-desktop.nix などが使う)。
  # my.lanSubnet = "192.168.11.0/24";

  # JISキーボードを繋ぐ場合だけ指定する(`sudo keyd monitor` で確認)。
  # my.jisKeyboardIds = [ "xxxx:xxxx:xxxxxxxx" ];

  # 高解像度モニターでSteamのUIが小さい場合だけ指定する。
  # my.steamDesktopScaling = "1.5";

  # インストールに使ったNixOSのバージョン(生成された configuration.nix の値)。
  system.stateVersion = "26.11";
}
