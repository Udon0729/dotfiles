# 新しいホストのひな形。デスクトップの構成は共通 (modules/) から引き継がれる。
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

  ];

  networking.hostName = "@HOSTNAME@";

  # このPCのユーザーと、このリポジトリの置き場所 (modules/user.nix)。
  my.user.name = "@USER@";
  my.dotfiles.path = "@DOTFILES@";

  # セッションとシェルは既定で Plasma と Hyprland (capsule / ilyamiro / Meridian) が
  # 入る (modules/defaults.nix)。この機体で外すものだけをここに書く:
  # my.sessions.plasma.enable = false;
  # my.sessions.hyprland.shells.meridian.enable = false;
  # my.sessions.hyprland.shells.horizon.enable = true; # Horizon rice を足す
  # my.sessions.default = "hyprland"; # SDDMの既定。未指定なら hyprland (無効なら plasma)

  # Tailscale SSHは共通で有効。初回だけ `sudo tailscale up` でログインする。

  # リモートデスクトップの受け側 (wayvnc + Sunshine + Hyprlandへの自動ログイン)、自宅LANの
  # 範囲、JISキーボードのID、SteamのUI倍率も既定で入る (modules/defaults.nix)。
  # この機体で変えるものだけを書く:
  # my.remoteDesktop.enable = false;
  # my.steamDesktopScaling = null;

  # インストールに使ったNixOSのバージョン(生成された configuration.nix の値)。
  system.stateVersion = "@STATE_VERSION@";
}
