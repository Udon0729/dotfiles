{ config, lib, pkgs, ... }:

# GitHub CLI (gh) と git の GitHub 認証。
#
# gh は既定でトークンをデスクトップの鍵束 (Secret Service) に保存する。鍵束は
# セッションごとのもので、インストール直後のデスクトップで保存したログインは、
# 再起動後の別のセッションからは読めない (gh が未ログインになる)。
#
# ここでは鍵束に頼らない: トークンは秘密として暗号化して引き継いであり
# (secrets/manifest.nix の github_token)、起動のたびに sops-nix が復号する。
# gh をラッパーにして、実行のたびにそのファイルから GH_TOKEN を渡す。
# ディスクにもホームにも平文は残らない。
#
#   - 一時的に別のトークンで動かす:  GH_TOKEN=<トークン> gh ...
#   - 引き継いだトークンを使わず、gh 自身のログインで動かす:  GH_TOKEN= gh ...
#     (`gh auth login` や `gh auth refresh` をやり直すときもこの形)
let
  tokenFile = config.sops.secrets.github_token.path;

  wrapper = pkgs.writeShellScript "gh" ''
    # 呼び出し側が GH_TOKEN / GITHUB_TOKEN を (空でも) 指定していれば何もしない。
    if [ -z "''${GH_TOKEN+set}" ] && [ -z "''${GITHUB_TOKEN+set}" ] && [ -r ${lib.escapeShellArg tokenFile} ]; then
      GH_TOKEN="$(< ${lib.escapeShellArg tokenFile})"
      export GH_TOKEN
    fi
    exec ${pkgs.gh}/bin/gh "$@"
  '';

  gh = pkgs.symlinkJoin {
    name = "gh-with-handed-over-token-${pkgs.gh.version}";
    paths = [ pkgs.gh ];
    postBuild = ''
      rm $out/bin/gh
      ln -s ${wrapper} $out/bin/gh
    '';
  };
in
{
  environment.systemPackages = [ gh ];

  # git の https://github.com への認証も gh に任せる (`gh auth setup-git` が
  # ~/.gitconfig に書くものと同じ。あちらは gh の /nix/store のパスを書き込む
  # ので、ここでは変わらないパスで宣言する)。先頭の "" は、ほかで設定された
  # ヘルパーを使わないという git の書き方。
  programs.git.enable = true;
  programs.git.config.credential = lib.genAttrs [ "https://github.com" "https://gist.github.com" ] (_: {
    helper = [ "" "!/run/current-system/sw/bin/gh auth git-credential" ];
  });
}
