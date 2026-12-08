# 引き継ぐ秘密の一覧と配置先。ここが唯一の定義で、modules/secrets.nix
# (配置) と secrets.sh (暗号化・照合) の両方が読む。値そのものは同じ
# 名前のキーで secrets.yaml に暗号化して入っている。
#
#   home    = "<パス>"   $HOME からの相対パス。/run/secrets/<名前> への
#                        リンクを置く (所有者はユーザー、0600)。
#   seed    = true       リンクにせず、ファイルが無いときだけコピーする。
#                        アプリが書き換えるファイルに使う。
#   command = "<コマンド>" ファイルではなくコマンドの出力を値にする
#                        (secrets.sh capture が実行する)。home が無い秘密は
#                        /run/secrets/<名前> に置かれるだけで、使う側が読む。
#
# 足すとき: ここに1行足し、秘密を持っている機体で ./secrets.sh capture。
#
# 入れないもの: 使うたびに更新される OAuth のリフレッシュトークン
# (Claude Code, Codex, wrangler)。機体間でコピーすると片方が無効になる。
{
  ssh_id_ed25519 = { home = ".ssh/id_ed25519"; };
  ssh_id_ed25519_pub = { home = ".ssh/id_ed25519.pub"; };
  ssh_config = { home = ".ssh/config"; };

  # ssh がホストを追記するので、最初の1回だけコピーする。
  ssh_known_hosts = { home = ".ssh/known_hosts"; seed = true; };

  # 天気ウィジェットの OpenWeather API キー。
  weather_env = { home = ".config/hypr/scripts/quickshell/calendar/.env"; };

  # gh のトークン。/run/secrets/github_token に置かれ、gh のラッパーが実行の
  # たびに読む (modules/github.nix)。鍵束にもホームにも保存しない。
  # capture は gh 自身のログインがあればそれを、無ければ引き継いだものを写す。
  github_token = { command = "GH_TOKEN= gh auth token 2>/dev/null || gh auth token"; };
}
