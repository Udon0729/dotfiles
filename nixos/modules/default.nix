# 全ホスト共通のデスクトップ構成。各ホストは hosts/<名前>/default.nix から
# これを import し、機体固有の値とオプトインのモジュールだけを足す。
# セッションとシェルの既定は defaults.nix にあり、sessions.nix の my.sessions.* でホストごとに変えられる
# (ilyamiro-shell / horizon-shell / qylock は選んだシェルの分だけ有効になる)。
{
  imports = [
    ./user.nix
    ./home.nix
    ./desktop.nix
    ./sessions.nix
    ./defaults.nix
    ./lan.nix
    ./tailscale.nix
    ./jis-keyboard.nix
    ./steam.nix
    ./ilyamiro-shell.nix
    ./qylock.nix
    ./games.nix
    ./computer-use.nix
    ./orca.nix
    ./horizon-shell.nix
    ./github.nix
    ./agent-tools.nix
    ./meridian-units.nix
    ./remote-desktop.nix
  ];
}
