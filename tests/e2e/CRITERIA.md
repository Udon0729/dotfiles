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
| A1 | README 先頭の 1 コマンドだけで終わる。途中で人の入力を求めない (README が前提として明記した事前のサインインを除く) |
| A2 | 終了コード 0 で、3 時間以内に終わる |

### B. システム

| ID | 基準 |
|---|---|
| B1 | 再起動後、手を触れずに `graphical.target` に到達する |
| B2 | `/run/current-system` が、テスト対象のコミットの `nixosConfigurations.<ホスト名>` の toplevel と同じストアパス |
| B3 | ホスト名が指定した名前 |
| B4 | 失敗した system ユニットが無い (`systemctl --failed` が空) |
| B5 | Hyprland セッションが選べる: `/run/current-system/sw/share/wayland-sessions/hyprland.desktop` があり、`display-manager.service` が active。加えて (初回の実行後に追加)、SDDM が実際に読むセッションのディレクトリ (`/etc/sddm.conf` と `/etc/sddm.conf.d/*.conf` の `SessionDir`) にも `hyprland.desktop` がある |
| B6 | 選んだシェル (ひな形の既定 = capsule / Ukishima) の実行ファイル `quickshell` が PATH にある |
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
| F1 | 上の全項目を、ユーザー名もホスト名も今の機体と違う VM で満たす (A〜E がすべて PASS のときだけ PASS) |
| F2 | テスト対象のコミットで、`nixos/hosts/<名前>/` と `machines/<名前>/` の外に (この検査自身が探す文字列を書いている `tests/e2e/` を除く)、ユーザー名 `munaoka` の直書きが無い (`git grep -n munaoka`) |
| F3 | 同じく、ホスト名 `nixos` を前提にした記述が無い: `ASSET_HOST=nixos`、`hosts/nixos`、`machines/nixos`、`#nixos`、`nixosConfigurations.nixos` |
| F4 | 再起動後の VM のホームと `/etc` に、`munaoka` を含むパスへのリンクや設定値が無い (`~/.config`、`~/.local`、`~/.ssh`、`/etc` を検索) |

### G. 既にあるファイルを消さない

2 通り目の組み合わせでは、1 コマンドの前に `~/.config/hypr/old-file`、`~/.bashrc`、
`~/.ssh/config` を置いておく (rsync 方式だった機体からの移行を模す)。

| ID | 基準 |
|---|---|
| G1 | 先に置いたファイルが、内容そのままで退避先 (`~/.config/hypr.pre-hm/old-file`、`~/.bashrc.pre-hm`、`~/.ssh/config.pre-sops`) に残っている。A〜F はこの場合も全項目通る |

## 記録

ハーネスは 1 コマンドの出力、各項目の PASS/FAIL と理由、失敗時の該当ログを
結果ディレクトリに残す。FAIL が 1 つでもあれば終了コードは 1。
