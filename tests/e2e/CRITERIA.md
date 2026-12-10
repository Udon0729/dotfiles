# 通しテストの合否基準

「すべての設定が、1コマンドで、安全に、確実に引き継がれる」を、空の VM で
機械的に確かめるための基準。**実装を直す前に決めたもの**で、実装に合わせて
緩めない。通らない項目は通らないまま報告する。

## 前提 (テストが用意するもの)

- VM: QEMU/KVM、UEFI、空のディスク 1 台。インストール直後の最小構成の NixOS
  が入っている (sshd、git なし、flakes 未設定)。
- VM のユーザー名とホスト名は、今の機体の値 (`munaoka` / `nixos`) とは
  **違う名前** で、**リポジトリのどこにも登録していない** ものにする (既定は
  `tester` / `e2evm`)。合格には、少なくとも 2 通りの組み合わせで全項目が
  通ることが要る。以下の `<ユーザー>` と
  `~` はその VM のユーザーを指す。
- VM に入れる秘密はすべてテスト用のダミー。本物の鍵・トークンは使わない。
  1Password などの外部の保管庫は、ダミーの値を返す代役に置き換える。
- 代役を使った項目は、結果に「何を代役にしたか」を必ず書く。代役で通った
  ことを、本物で確かめたことにしない。
- テスト対象のコミットを写したリポジトリ。ホスト定義は README の手順どおり
  ひな形から作る (テスト専用の近道を使わない)。
- ハーネスの都合で足すもの: 操作用の sshd と鍵、再起動後の検査を走らせる
  systemd ユニット (SMBIOS 資格情報で注入。対象の構成は変えない)。

## 手順

1. README の先頭に書かれた「1コマンド」を、ホスト名と接続先だけを埋めて
   そのまま実行する。標準入力は閉じる。
2. VM を再起動する (コマンド自身が再起動するなら何もしない)。
3. 再起動後の VM の中で下の検査を行う。

## 基準

合格は **全項目が通ること**。

### A. 1コマンド

| ID | 基準 |
|---|---|
| A1 | README 先頭の 1 コマンドだけで終わる。途中で人の入力を求めない (1Password の 1 回だけを除く。GitHub と Tailscale のサインインは求めない) |
| A2 | 終了コード 0 で、3 時間以内に終わる |

### B. システム

| ID | 基準 |
|---|---|
| B1 | 再起動後、手を触れずに `graphical.target` に到達する |
| B2 | `/run/current-system` が、テスト対象のコミットの `nixosConfigurations.<ホスト名>` の toplevel と同じストアパス |
| B3 | ホスト名が指定した名前 |
| B4 | 失敗した system ユニットが無い (`systemctl --failed` が空) |
| B5 | Hyprland セッションが選べる: `/run/current-system/sw/share/wayland-sessions/hyprland.desktop` があり、`display-manager.service` が active。加えて (初回の実行後に追加)、SDDM が実際に読むセッションのディレクトリ (`/etc/sddm.conf` と `/etc/sddm.conf.d/*.conf` の `SessionDir`) にも `hyprland.desktop` があり、SDDM の `DefaultSession` が `hyprland.desktop` (ログイン画面で選ばなくてよい) |
| B6 | 既定のシェル (capsule / Ukishima) の実行ファイル `quickshell` が PATH にある |
| B7 | ユーザー `<ユーザー>` が存在し、`wheel` に属し、ログインできるパスワードを持つ (`/etc/shadow` のハッシュが空でもロックでもない) |

### C. ユーザー設定

「リポジトリのファイル」はテスト対象のコミットで追跡されているファイル。

| ID | 基準 |
|---|---|
| C1 | `config/hypr/` の全ファイルが `~/.config/hypr/` の同じ相対パスにあり、内容が一致する |
| C2 | `hyprland.lua` が無条件に読む `~/.config/hypr/monitors.lua` がある (空でもよい) |
| C3 | `config/` のほかの全ディレクトリも同様に `~/.config/<名前>/` と一致する |
| C4 | 選んだシェルの設定: `share/quickshell/ukishima/` の全ファイルが `~/.local/share/quickshell/ukishima/` と一致し、`state/` の全ファイルが `~/.local/state/` にある |
| C5 | `home/` の全ファイルが `~/` の同じ相対パスにあり内容が一致する。`home/.local/bin/` のものは実行可能 |
| C6 | 上のファイルはすべて `<ユーザー>` が読める。`~/.config/hypr/hyprland.lua` は `<ユーザー>` が書き換えられる (ライスを手で直せる) |

### D. 秘密 (ダミー)

対象: `~/.ssh/id_ed25519`、`~/.ssh/id_ed25519.pub`、`~/.ssh/config`、
`~/.ssh/known_hosts`、`~/.config/hypr/scripts/quickshell/calendar/.env`。
権限と所有者はリンクをたどった先で見る。

| ID | 基準 |
|---|---|
| D1 | 5 つすべてがあり、内容がダミーの原本と一致する |
| D2 | すべて所有者 `<ユーザー>`。`id_ed25519` と `.env` は 0600、ほかは group/other に書き込み権限が無い。`~/.ssh` は `<ユーザー>` 所有の 0700 |
| D3 | `<ユーザー>` として `ssh-keygen -y -f ~/.ssh/id_ed25519` が通り、`.pub` と一致する (ssh が権限を受け入れる) |
| D4 | ダミーの秘密の平文が `/nix/store` に無い |
| D5 | 復号用の鍵をディスクに置く方式なら、そのファイルは root 所有で group/other から読めない |

### E. その後も使える

| ID | 基準 |
|---|---|
| E1 | 引き継いだ機体の上で、README に書かれた更新コマンド (構成の再適用) が終了コード 0 で通り、その後も B2・C1・D1 が成り立つ |

### F. 名前に依存しない

| ID | 基準 |
|---|---|
| F1 | 上と下の全項目を、ユーザー名もホスト名も今の機体と違う VM で満たす (ほかがすべて PASS のときだけ PASS) |
| F2 | テスト対象のコミットで、`nixos/hosts/<名前>/` と `machines/<名前>/` の外に (この検査自身が探す文字列を書いている `tests/e2e/` を除く)、ユーザー名 `munaoka` の直書きが無い (`git grep -n munaoka`) |
| F3 | 同じく、ホスト名 `nixos` を前提にした記述が無い: `ASSET_HOST=nixos`、`hosts/nixos`、`machines/nixos`、`#nixos`、`nixosConfigurations.nixos` |
| F4 | 再起動後の VM のホームと `/etc` に、`munaoka` を含むパスへのリンクや設定値が無い (`~/.config`、`~/.local`、`~/.ssh`、`/etc` を検索) |

### G. 既にあるファイルを消さない

2 通り目の組み合わせでは、1 コマンドの前に `~/.config/hypr/old-file`、`~/.bashrc`、
`~/.ssh/config` を置いておく (rsync 方式だった機体からの移行を模す)。

| ID | 基準 |
|---|---|
| G1 | 先に置いたファイルが、内容そのままで退避先 (`~/.config/hypr.pre-hm/old-file`、`~/.bashrc.pre-hm`、`~/.ssh/config.pre-sops`) に残っている。A〜F と H〜J はこの場合も全項目通る |

### H. 手で入れていたコマンド (2 回目の追加。実装より先に決めた)

今の機体で NixOS の構成の外に手で入れていたコマンド。再起動後、`<ユーザー>` の
ログインシェル (`bash -lc`) で、デスクトップのセッション無しで実行する。本体は
VM が本物の配布元から取得する (代役なし)。

| ID | 基準 |
|---|---|
| H1 | `claude --version` が終了コード 0 で `<版> (Claude Code)` を出す。その版は、同じ時点で配布元が `latest` として出している版と一致する (固定した古い版ではない) |
| H2 | `opencode --version` が終了コード 0。その版は、同じ時点の npm の `@opencode/cli-linux-x64` の latest と一致する |
| H3 | `codex --version` が終了コード 0。`codex-update --help` が終了コード 0 で、スクリプトに `/etc/nixos` や特定のホスト名の直書きが無い |
| H4 | `wrangler --version` と `cf --version` が終了コード 0 |
| H5 | `block-antigravity-hook --check agy` が `BLOCK`、`--check ls` が `ok` を出す。Claude Code の設定 (`~/.claude/settings.json`) の PreToolUse がこのフックを `<ユーザー>` のホームのパスで呼び、Codex (`~/.codex/hooks.json`、`~/.codex/rules/default.rules`) と OpenCode (`~/.config/opencode/opencode.jsonc`) にも同じ禁止が入っている |
| H6 | `wayluse --version` が終了コード 0 で、ユーザーの systemd ユニット `wayluse.service` が `graphical-session.target` から起動される定義になっている |
| H7 | `claude` と `opencode` の本体は、手で張った `/nix/store` へのリンクに頼らない: ランチャーのディレクトリ (`~/.local/share/{claude-code,opencode}-launcher`) に `/nix/store` を直接指すリンクが無く、本体の ELF インタープリターが `/nix/store/` で始まらない (構成が用意する固定のパスを指す) |
| H8 | `tests/e2e/expected-commands.txt` (今の機体で手で入れていたコマンドのうち、引き継ぐと決めたもの) の全コマンドが `command -v` で見つかる。加えて `compgen -c` の結果を `commands.txt` に残す (今の機体との突き合わせ用。合否には使わない) |

### I. gh のログインが再起動後も残る

ダミーの GitHub トークンは実行ごとに乱数で作る。**再起動後の検査は代役ではなく
本物の `gh` (構成が入れたもの) で行う。** 検査の時点で、鍵束 (Secret Service)
の動いているセッションは無い。1 コマンドは GitHub にサインインしない
(リポジトリは public で、トークンは switch のあと sops が置く
`/run/secrets/github_token` から来る)。代役の gh はトークンを渡さない。

| ID | 基準 |
|---|---|
| I1 | 再起動後、`<ユーザー>` の `gh auth token` がダミーのトークンを出す。`git credential fill` (https://github.com) も同じトークンを返す |
| I2 | 再起動後、`gh auth status` が終了コード 0。ダミーのトークンは本物の GitHub では通らないので、VM では GitHub の API だけを代役にする (ダミーのトークンを持つ要求にだけ 200 を返す)。本物のトークンでの確認は VM の外で別に行い、結果に分けて書く |
| I3 | ダミーのトークンの平文が `/nix/store` にも、`<ユーザー>` のホームのファイルにも無い |

### J. Tailscale と大きなファイル (1 コマンドの中で済ませる)

| ID | 基準 |
|---|---|
| J1 | 1 コマンドが Tailscale へ参加する。1Password に auth key があれば、ブラウザを開かずに `tailscale up` を呼ぶ。VM では `tailscale` を代役にし、1 コマンドが `up` を呼んだことを確かめる (本物の tailnet へのログインは VM では確かめられない) |
| J2 | 再起動後、`targets.sh` の `ASSET_DIRS` がすべて `~` にあり、取得元 (テストではダミーのファイルを置いたディレクトリ。接続先として 1 コマンドに渡す) の全ファイルと内容が一致する |
| J3 | 取得元の機体の名前が共通部分に直書きされていない: 取得元は `targets.sh` の 1 か所の設定か、tailnet 上の探索で決まる (`fetch-assets.sh` と `install.sh` に機体名が無い) |

### K. Meridian のユーザーユニット (3 回目の追加。実装より先に決めた)

Meridian セッション (`config/hypr/meridian/scripts/session`) は systemd のユーザー
ユニット `hyprland-meridian.target` を起動する。今の機体では、このユニット群を
`~/.config/systemd/user` に手で置いていた。

| ID | 基準 |
|---|---|
| K1 | Meridian シェルを有効にした機体 (既定) で、`hyprland-meridian.target`、それが `Wants=` で挙げる全ユニット、セッションのスクリプトが名前で呼ぶユニット (`config/hypr/meridian/scripts/` に現れる `hyprland-meridian-*.service`) が、`<ユーザー>` のユーザーユニットの探索パス (`/etc/systemd/user` か `~/.config/systemd/user`) にある。各 service の `ExecStart` の実行ファイルが (`%h` を `<ユーザー>` のホームとして) 存在して実行でき、ユニットに `munaoka` を含むパスが無い |

### L. install.sh だけで済む (4 回目の追加。実装より先に決めた)

1 コマンドのあとに残る手作業は、1Password のサインイン 1 回と、機体間で
コピーできないログイン (Claude Code、Codex、wrangler、Antigravity など) だけに
する。GitHub と Tailscale はサインインしない (前者は public な clone と
`github_token`、後者は auth key で済ませる)。

| ID | 基準 |
|---|---|
| L1 | `claude`、`opencode`、`wrangler`、`cf` の本体は 1 コマンドの中で入る: 再起動後、どのコマンドも実行する前の時点で、`~/.local/share/claude-code-launcher/current`、`~/.local/share/opencode-launcher/current`、`~/.local/share/npm-global/bin/{wrangler,cf}` が実行可能なファイルとしてある |
| L2 | 作られたホスト定義 (`nixos/hosts/<ホスト名>/`) は 1 コマンドがコミットして push する: 再起動後、作業コピーでその下に未コミットの変更が無く、取得元のリポジトリ (テストでは VM の中に置いた bare リポジトリ) のいずれかのブランチに同じ内容がある |
| L3 | 1 コマンドの出力に、残った手作業の一覧 (`Still by hand`、`Not finished`) が無い |
| L4 | 新しい機体の最初のセッションで壁紙が出る: 使用中の壁紙へのリンク `~/.local/state/hyprland-capsule/current-wallpaper` が、セッション開始時に呼ばれる `set-wallpaper --restore` によって (自動ログインでセッションが起動していればその時点で、していなければ検査がこのコマンドを実行して) 作られ、`state/` の初期値が指す、実在する画像を指している。(この項目は最初「追跡をやめた `~/.config/hypr/capsule/current-wallpaper`」と書いていた。追跡しているファイルを消すと、セッションがそのリンクを書き換え済みの機体で `git pull` が止まる (M1) ので、リンクの置き場所を状態のディレクトリへ移す方式に変え、場所の記述だけを直した。確かめる内容は同じ) |

### M. 取り直して再実行できる (4 回目の追加)

流れ `upgrade`: 空の VM で、まず古い main (`f99f22d`。ひな形が `my.sessions.hyprland`
と capsule だけを明示していた頃) の 1 コマンドを実行する。ホスト定義は当時の
install.sh のとおり未コミットのまま残る。機体を再起動し、その機体で一度ログイン
した状態を模して当時の `set-wallpaper --restore` を実行する (追跡しているリンクが
書き換わる)。そのあと取得元をテスト対象のコミットへ進め、`git pull && ./install.sh`
を実行して再起動する。

| ID | 基準 |
|---|---|
| M1 | ホスト定義が未コミットのままでも `git pull` が止まらず、2 回目の `./install.sh` が終了コード 0 で終わる。再起動後、A〜L の全項目をテスト対象のコミットに対して満たす (流れ `install` の実行では対象外として PASS 表示) |

## 記録

ハーネスは 1 コマンドの出力、各項目の PASS/FAIL と理由、失敗時の該当ログを
結果ディレクトリに残す。FAIL が 1 つでもあれば終了コードは 1。
