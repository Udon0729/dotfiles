# 秘密の配置 (sops-nix)。
#
# 一覧と配置先は ../secrets/manifest.nix、暗号化した値は
# ../secrets/secrets.yaml。復号に使う age の秘密鍵は 1Password にあり、
# `./secrets.sh unlock` が my.secrets.keyFile に置く (リポジトリには無い)。
{ config, lib, pkgs, inputs, ... }:

let
  cfg = config.my.secrets;
  user = config.users.users.${cfg.user};
  normalUsers = lib.attrNames (lib.filterAttrs (_: u: u.isNormalUser) config.users.users);

  manifest = import ../secrets/manifest.nix;
  placed = lib.filterAttrs (_: s: s ? home) manifest;
  linked = lib.filterAttrs (_: s: !(s.seed or false)) placed;
  seeded = lib.filterAttrs (_: s: s.seed or false) placed;

  # ~/.config/<名前> が作業コピーへのリンクになるもの (modules/home.nix) は、
  # そのリンクができる前でも同じ場所を指すよう、作業コピー側のパスに置く。
  target = s:
    let m = builtins.match "\\.config/([^/]+)/(.+)" s.home; in
    if m != null && builtins.pathExists (../../config + "/${builtins.head m}") then
      "${config.my.dotfiles.path}/config/${builtins.head m}/${builtins.elemAt m 1}"
    else
      "${user.home}/${s.home}";
  runAsUser = "${pkgs.util-linux}/bin/runuser -u ${cfg.user} --";
  quoted = paths: lib.concatMapStringsSep " " lib.escapeShellArg paths;
in
{
  imports = [ inputs.sops-nix.nixosModules.sops ];

  options.my.secrets = {
    sopsFile = lib.mkOption {
      type = lib.types.path;
      default = ../secrets/secrets.yaml;
      description = ''
        manifest.nix の名前をキーに持つ、sops で暗号化した YAML。
        テストではダミーの鍵で暗号化したファイルに差し替えられる。
      '';
    };
    keyFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/sops-nix/key.txt";
      description = "復号に使う age の秘密鍵 (root だけが読める)。";
    };
    user = lib.mkOption {
      type = lib.types.str;
      default = if lib.length normalUsers == 1 then lib.head normalUsers else "";
      defaultText = lib.literalMD "この構成でただ一人の通常ユーザー";
      description = ''
        秘密を受け取るユーザー。名前はここには書かず、既定では構成が
        定義している通常ユーザー (users.users の isNormalUser) を使う。
      '';
    };
  };

  config = {
    assertions = [{
      assertion = cfg.user != "";
      message = "my.secrets.user: 通常ユーザーが ${toString (lib.length normalUsers)} 人いるので、秘密を受け取るユーザーを指定してください。";
    }];

    sops.defaultSopsFile = cfg.sopsFile;
    sops.age.keyFile = cfg.keyFile;
    # 鍵は keyFile だけ。ホストの SSH 鍵からは導出しない。
    sops.age.sshKeyPaths = [ ];
    sops.gnupg.sshKeyPaths = [ ];

    sops.secrets = lib.mapAttrs (name: s:
      {
        owner = cfg.user;
        mode = "0600";
      } // lib.optionalAttrs (linked ? ${name}) { path = target s; }) manifest;

    system.activationScripts = {
      # sops-nix はリンクの親ディレクトリを root 所有で作り、同じ場所の
      # 既存ファイルを黙って消す。先にユーザーとしてディレクトリを作り、
      # リンクでない既存ファイルは <名前>.pre-sops に写しを残す (復号に
      # 失敗した場合、元のファイルはそのまま残る)。
      secretsHomeDirs = lib.stringAfter [ "users" "groups" ] ''
        if [ -d ${lib.escapeShellArg user.home} ]; then
          ${runAsUser} ${pkgs.coreutils}/bin/mkdir -p -- ${
            quoted (lib.unique (map (s: dirOf (target s)) (lib.attrValues placed)))
          } || true
          ${lib.optionalString (lib.any (s: lib.hasPrefix ".ssh/" s.home) (lib.attrValues placed)) ''
            ${pkgs.coreutils}/bin/chmod 700 ${lib.escapeShellArg "${user.home}/.ssh"} || true
          ''}
          for f in ${quoted (map target (lib.attrValues linked))}; do
            if [ -e "$f" ] && [ ! -L "$f" ]; then
              ${pkgs.coreutils}/bin/cp -p --backup=numbered -- "$f" "$f.pre-sops" || true
            fi
          done
        fi
      '';
      setupSecrets.deps = [ "secretsHomeDirs" ];

      secretsSeed = lib.stringAfter [ "setupSecrets" ] (''
        # 置き換えたファイルと中身が同じなら、写しは要らない。
        for f in ${quoted (map target (lib.attrValues linked))}; do
          if [ -f "$f.pre-sops" ] && ${pkgs.diffutils}/bin/cmp -s -- "$f" "$f.pre-sops"; then
            ${pkgs.coreutils}/bin/rm -f -- "$f.pre-sops"
          fi
        done
      '' + lib.concatStrings (lib.mapAttrsToList (name: s: ''
        # seed = true: 無いときだけコピーし、以後はアプリに任せる。
        if [ -r ${config.sops.secrets.${name}.path} ] && [ ! -e ${lib.escapeShellArg (target s)} ]; then
          ${runAsUser} ${pkgs.coreutils}/bin/install -m 600 -- \
            ${config.sops.secrets.${name}.path} ${lib.escapeShellArg (target s)} || true
        fi
      '') seeded));
    };

    # 秘密の編集と鍵の扱いに使う (secrets.sh)。
    environment.systemPackages = [ pkgs.age pkgs.sops ];
  };
}
