# dotfiles

NixOS のシステム構成とユーザーのデスクトップ設定をまとめたリポジトリ。
ホスト: `nixos` (AMD, systemd-boot, stateVersion 26.05, 4K@120Hz + 1024x600)。

## レイアウト

| パス | 実体 | 管理対象 |
|---|---|---|
| `nixos/` | `/etc/nixos` のコピー | flake (下の「NixOS 構成」を参照) |
| `config/<名前>/` | `~/.config/<名前>` | Hyprland (Lua + Quickshell)、Niri + Noctalia、kitty、ghostty、fcitx5、GTK/Qt テーマ、EasyEffects、touhou-theme、tmux、zed など。一覧は `targets.sh` の `CONFIG_DIRS` |
| `home/` | `~/` | `.bashrc`、`.profile`、`.gtkrc-2.0`、`.config/starship.toml`、`.local/bin` のスクリプト (`HOME_FILES`) |
| `machines/<ホスト名>/config/` | `~/.config` の一部 | 機体ごとのモニター配置など (`HOST_FILES`)。ホスト間で共有しない |
| `share/` | `~/.local/share` の一部 | Ukishima シェル (固定した上流 + ローカル変更)、qylock のラッパーとテーマ一覧、アイコン、GTK テーマ (`SHARE_DIRS`) |
| `state/` | `~/.local/state` の一部 | セッションの初期状態 (Ukishima の設定、選択中の壁紙とテーマ)。無い場合だけ配置 (`STATE_FILES`) |
| `targets.sh` | — | 各スクリプトが共有する管理対象の定義 |
| `setup.sh` | — | 新しい PC を一括でセットアップする |
| `fetch-assets.sh` | — | 壁紙など git に入れない大きなファイルを取得する |
| `secrets.sh` | — | 暗号化した秘密 (`nixos/secrets/`) と、その復号鍵を扱う |

## NixOS 構成

| パス | 内容 |
|---|---|
| `nixos/flake.nix` | 入力のピン留めとホスト一覧 (`hosts = [ ... ]`) |
| `nixos/modules/` | 全ホスト共通のデスクトップ構成。`default.nix` が共通セットを import する |
| `nixos/modules/remote-desktop.nix` | オプトイン: Tailscale SSH、wayvnc、Sunshine、Hyprland 自動ログイン |
| `nixos/modules/secrets.nix` | 秘密の復号と配置 (sops-nix)。一覧は `nixos/secrets/manifest.nix` |
| `nixos/secrets/` | 秘密の一覧と配置先 (`manifest.nix`)、age で暗号化した値 (`secrets.yaml`) |
| `nixos/hosts/nixos/` | この PC 固有: ハードウェア、性能調整、ホームサーバー、JIS キーボード ID、Steam 倍率 |
| `nixos/hosts/_template/` | 新しいホストのひな形 (デスクトップのみ) |
| `nixos/patches/` | パッケージへ当てるパッチ |

機体ごとに変わる値はホスト側で指定する:

- `my.jisKeyboardIds` — JIS として扱うキーボードの keyd ID。空なら keyd は無効
- `my.steamDesktopScaling` — Steam の UI 倍率。未指定なら素の Steam

### 新しいPCを追加する (1コマンド)

前提: 新しい PC に NixOS を UEFI でインストールし、ユーザー `munaoka` でログイン
していること。その PC 上で次を実行する:

```sh
nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/setup.sh <ホスト名>'
```

`setup.sh <ホスト名>` が順に行うこと (途中で止まっても再実行できる):

1. `nixos/hosts/<ホスト名>/` をひな形とその PC のハードウェア設定から作る
2. 秘密の復号鍵を 1Password から取り出して置く (1Password に1回サインインする)
3. システムをビルドして切り替え、`/etc/nixos` にも反映する。このとき SSH 鍵と
   設定、天気ウィジェットの API キー、GitHub のトークンが配置される
4. Tailscale に参加する (初回はブラウザでログイン)
5. ユーザーセッションを反映する: `~/.config`、ホームのファイル、Ukishima シェル、
   qylock、アイコン、セッションの初期状態 (壁紙やテーマの選択)
6. 壁紙と qylock のテーマを、それを持っている PC (`ASSET_HOST`) から Tailscale SSH
   経由で取得する

終わったら再起動し、ログイン画面のセッション選択で Hyprland を選ぶ。

残る手作業:

- モニター配置: nwg-displays で配置してから `./sync.sh` → コミット
  (`machines/<ホスト名>/` に保存される)
- 新しいホストのコミットと push
- 機体間でコピーできないログイン: Claude Code、Codex、wrangler、Antigravity、
  Zed、ブラウザ (下の「秘密」を参照)

`./setup.sh <ホスト名> --build-only` は、ホスト定義の作成とビルドだけを行い、
システムには何も反映しない。

### 秘密 (SSH 鍵、API キー、トークン)

秘密は age で暗号化して git に入れてある (sops-nix)。システムを有効化すると
復号され、ユーザーのホームに配置される。Tailscale も他の PC も要らない。

| 名前 | 配置先 | 備考 |
|---|---|---|
| `ssh_id_ed25519`、`ssh_id_ed25519_pub` | `~/.ssh/id_ed25519`、`.pub` | |
| `ssh_config` | `~/.ssh/config` | |
| `ssh_known_hosts` | `~/.ssh/known_hosts` | 無い場合だけコピー (ssh が追記するため) |
| `weather_env` | `~/.config/hypr/scripts/quickshell/calendar/.env` | 天気ウィジェットの API キー |
| `github_token` | `/run/secrets/github_token` | `setup.sh` が `gh auth login --with-token` で登録 |

一覧と配置先の定義は `nixos/secrets/manifest.nix` だけにある。配置先は
`/run/secrets/<名前>` へのリンクで、所有者はログインユーザー、モードは 0600。同じ場所に
別の中身のファイルが既にあった場合は `<名前>.pre-sops` として残る。

復号に使う age の秘密鍵はリポジトリには無く、1Password にある
(既定: vault `Private`、アイテム `dotfiles-sops-age-key`、フィールド `password`。
`targets.sh` の `SOPS_OP_*` で変更する)。各 PC には `/var/lib/sops-nix/key.txt`
として root だけが読める形で置く。

```sh
./secrets.sh unlock            # 1Password から鍵を取り出して置く (setup.sh が実行する)
./secrets.sh unlock <ファイル>  # 1Password を使わず、鍵のファイルから置く
./secrets.sh list              # 秘密の名前と配置先
./secrets.sh check             # 復号して、この PC のファイルと照合する
./secrets.sh capture           # この PC のファイルから secrets.yaml を作り直す
./secrets.sh register <ファイル> # 鍵を 1Password に保存する (最初の1回)
```

秘密を足す・更新する: `manifest.nix` に1行足し (更新だけなら不要)、その秘密を
持っている PC で `./secrets.sh capture` → コミット。暗号化は公開鍵だけで行うので
鍵は要らない。1Password CLI (`op`) は必要なときだけ nixpkgs から取得する。

入れていないもの:

- Claude Code、Codex、wrangler のログイン。OAuth のリフレッシュトークンは使う
  たびに更新され、コピーすると片方の PC が無効になるので、PC ごとにログインする
- keyring にあるもの (Antigravity、Zed の GitHub アカウント、ブラウザ)。
  ログインパスワードで暗号化されているので、PC ごとにログインする
- Tailscale。初回だけ `sudo tailscale up` でログインする

### git に入れないもの (壁紙、qylock のテーマ)

大きなアセット (`targets.sh` の `ASSET_DIRS`) は git には入れず、持っている PC から
rsync で直接運ぶ (取得元は `ASSET_HOST`)。

```sh
./fetch-assets.sh              # nixos から Tailscale SSH 経由で取得
./fetch-assets.sh -n           # 何がコピーされるかだけ表示
./fetch-assets.sh /mnt/backup  # マウントしたホームディレクトリのコピーから
```

再実行しても差分だけが転送され、手元のファイルは消えない。取得元に届かない
場合、qylock のテーマは上流リポジトリの固定コミットから取得する。

## セッション構成

- **Plasma 6**: 常設の退避先。SDDM(X11) の既定セッション
- **Niri 26.04**: max-bpc バックポート込み、Noctalia v5 シェル
- **Hyprland 0.55.4**: Lua 設定、hyprspace パッチ済み。`shell_profile.lua` がプロファイルを選択 (現在 `ilyamiro`)

## 使い方

### ライブ設定を取り込み直す (GUI で弄った後)

```sh
./sync.sh   # その後 git add / commit
```

### 別の rice・設定を試す (ブランチ運用)

- `main` = 今動いている構成。ブランチを切って試行し、戻すときは `main`
- 重要: 実体はライブ側 (`~/.config/hypr` 等)。ブランチを切ったら
  `./deploy.sh` で反映する
- `deploy.sh` は上書き前に `~/.local/state/dotfiles-snapshots/` へ
  自動スナップショットするため、いつでも `restore` で戻せる

```sh
git switch -c rice/hypr-next       # 実験開始
# ... 編集、./sync.sh、コミット ...
./deploy.sh hypr                   # ライブへ反映 (セッション再起動で確認)
git switch main && ./deploy.sh     # 気に入らなければ丸ごと戻す
```

対象の絞り込み: `./deploy.sh hypr kitty`、`./deploy.sh nixos` (sudo。引数なしの
deploy には含まれない)。

モニター配置など機体ごとのファイル (monitors.lua, monitor.kdl, noctalia.kdl,
kanshi/config など) は `machines/<ホスト名>/` に分けてあり、ディレクトリ単位の
deploy では触らない。`./deploy.sh host` はライブ側にファイルが無いときだけ
配置し、`--force host` で上書きする。保存済みのファイルが無い新しい機体では、
セッションが起動できるよう空のファイルを作る。

ロールバック:

```sh
./deploy.sh restore ~/.local/state/dotfiles-snapshots/<名前> [対象...]
```

### Hyprland プロファイル切替 (ブランチ不要、ツリー内)

ilyamiro / meridian / noctalia は同じツリー内のプロファイルで、
`shell_profile.lua` の 1 行で選択される:

```sh
./switch-profile.sh            # 現在値と一覧
./switch-profile.sh meridian   # 切替 + deploy (セッション再起動で適用)
```

### システム再構築 (nixos/ を変更した場合)

```sh
./deploy.sh nixos              # /etc/nixos へ反映
sudo nixos-rebuild switch --flake /etc/nixos   # ホスト名で構成が選ばれる
```

## 方針

- ライブ側 (`/etc/nixos`, `~/.config`) が一次。`sync.sh` で repo へ取り込んでからコミットする。
  `sync.sh` はライブ側の鏡像を作る (ライブで消したファイルは repo からも消える)
- `main` はこの PC で動いている構成。試作中の rice はブランチに置く (例: `rice/horizon`)
- `*backup*` / `*.bak` は git の履歴で代替するため追跡しない
- 生成物 (monitors.lua, monitor.kdl, noctalia.kdl など) は nwg-displays / Noctalia が書き換えるため、`machines/<ホスト名>/` に置く。コミット前に diff を確認する
- 秘密情報は平文では追跡しない。`.env` は `sync.sh` / `deploy.sh` も触らず、引き継ぐものは暗号化して `nixos/secrets/` に置く
