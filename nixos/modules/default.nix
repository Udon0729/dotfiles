# 全ホスト共通のデスクトップ構成。各ホストは hosts/<名前>/default.nix から
# これを import し、機体固有の値とオプトインのモジュールだけを足す。
{
  imports = [
    ./desktop.nix
    ./lan.nix
    ./tailscale.nix
    ./jis-keyboard.nix
    ./steam.nix
    ./ilyamiro-shell.nix
    ./qylock.nix
    ./games.nix
    ./computer-use.nix
    ./orca.nix
  ];
}
