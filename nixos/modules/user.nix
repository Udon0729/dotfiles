{ config, lib, ... }:

# このPCを使うユーザーと、このリポジトリの置き場所。
# どちらも機体ごとの値なので hosts/<名前>/default.nix で指定する
# (install.sh が実行したユーザーと置き場所を書き込む)。
# ほかのモジュールはユーザー名やホームを直接書かず、ここから引く。
let
  cfg = config.my.user;
in
{
  options.my.user = {
    name = lib.mkOption {
      type = lib.types.str;
      example = "alice";
      description = "このPCのログインユーザー。";
    };
    home = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = config.users.users.${cfg.name}.home;
      description = "そのユーザーのホームディレクトリ。";
    };
  };

  options.my.dotfiles.path = lib.mkOption {
    type = lib.types.str;
    example = "/home/alice/dotfiles";
    description = ''
      このリポジトリの作業コピーの絶対パス。~/.config などはここへの
      リンクになる (modules/home.nix)。
    '';
  };

  config = {
    # mutableUsersの既定値はtrueなので、現在のパスワードは維持される。
    users.users.${cfg.name} = {
      isNormalUser = true;
      description = cfg.name;

      extraGroups = [
        "wheel"
        "networkmanager"
        "video"
        "audio"
        "input"
        "i2c"
      ];
    };
  };
}
