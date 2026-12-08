# dotfiles

NixOS のシステム構成とユーザーのデスクトップ設定をまとめたリポジトリ。

## 新しい PC に引き継ぐ (1コマンド)

NixOS を UEFI でインストールしてログインした PC の上で、次を実行する:

```sh
nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/install.sh'
```

途中で求められるのは 2 つのサインインだけ: GitHub (このリポジトリが private の
ため) と 1Password (秘密の復号鍵を取り出すため)。終わったら再起動し、ログイン
画面のセッション選択で Hyprland を選ぶ。

ホスト名とユーザー名は、その PC のものがそのまま使われる。事前にリポジトリへ
書き足すものは無い。`install.sh` が行うこと (途中で止まっても再実行できる):

1. `nixos/hosts/<ホスト名>/` を作る: ひな形に、その PC のホスト名、実行した
   ユーザー、リポジトリの置き場所、インストール時のバージョンを書き込み、
   ハードウェア設定をその場で生成する
2. 秘密の復号鍵を 1Password から取り出して置く
3. `nixos-rebuild switch`: システム、ホームからこのリポジトリへのリンク
   (Home Manager)、秘密の配置 (sops-nix) が一度に行われる

- 別のホスト名にする: `~/dotfiles/install.sh <ホスト名>` (インストーラー既定の
  `nixos` のままで、同名の別の機体が既に登録されている場合など)
- ビルドだけ試す: `~/dotfiles/install.sh --build-only` (何も反映しない)

残る手作業:

- Tailscale: `sudo tailscale up` (初回だけブラウザでログイン)
- 壁紙と qylock のテーマ: `./fetch-assets.sh <持っている PC>` (下記)
- 作られたホスト定義のコミットと push
- モニター配置: nwg-displays で配置する (下の「機体ごとのファイル」)
- 機体間でコピーできないログイン: Claude Code、Codex、wrangler、Antigravity、
  Zed、ブラウザ (下の「秘密」を参照)

### 構成を変えたあとの再適用

```sh
nixos-rebuild switch --flake ~/dotfiles/nixos --sudo   # ホスト名で構成が選ばれる
```

`config/` などの中身を書き換えただけなら不要 (リンクなのでそのまま反映される)。
必要なのは `nixos/` を変えたときと、`config/` `home/` `share/` の直下に
ディレクトリやファイルを足したとき。

### 通しテスト

```sh
tests/e2e/run.sh                                   # 既定の名前の空の VM で
tests/e2e/run.sh --user <ユーザー名> --host <ホスト名>  # 別の名前で
```

空の NixOS の VM (QEMU) で上の 1 コマンドを実行し、再起動後に
`tests/e2e/CRITERIA.md` の基準を検査する。VM に入る秘密はすべてダミーで、
この PC のシステムとホームには何も反映しない。

## レイアウト

| パス | 実体 | 内容 |
|---|---|---|
| `nixos/` | flake | システム構成 (下の「NixOS 構成」) |
| `config/<名前>/` | `~/.config/<名前>` からのリンク先 | Hyprland (Lua + Quickshell)、kitty、ghostty、fcitx5、GTK テーマ、EasyEffects、touhou-theme、tmux、zed など |
| `home/` | `~/` の各ファイルからのリンク先 | `.bashrc`、`.profile`、`.gtkrc-2.0`、`.config/starship.toml`、`.local/bin` のスクリプト |
| `share/` | `~/.local/share` の一部からのリンク先 | Ukishima シェル (固定した上流 + ローカル変更)、qylock のラッパーとテーマ一覧、アイコン |
| `state/` | `~/.local/state` の一部 | セッションの初期状態 (Ukishima の設定、選択中の壁紙とテーマ)。無い場合だけコピーする。`@HOME@` はホームに置き換わる |
| `machines/<ホスト名>/config/` | `~/.config` の一部 | 機体ごとのモニター配置など。ホスト間で共有しない |
| `install.sh` | — | この PC に引き継ぐ (上記) |
| `secrets.sh` | — | 暗号化した秘密と復号鍵の操作 |
| `fetch-assets.sh` | — | 壁紙など git に入れない大きなファイルを取得する |
| `tests/e2e/` | — | 通しテスト |

何をどこへリンクするかの一覧は無い。`nixos/modules/home.nix` がリポジトリの
中身から決める: `config/` の各ディレクトリ、`home/` の各ファイル、`share/` の
各ディレクトリ (`icons` `quickshell` `themes` はその中身ごと)。

## NixOS 構成

| パス | 内容 |
|---|---|
| `nixos/flake.nix` | 入力のピン留め。`hosts/` の下のディレクトリがそのままホストになる |
| `nixos/modules/` | 全ホスト共通のデスクトップ構成。`default.nix` が共通セットを import する |
| `nixos/modules/user.nix` | ユーザー名とリポジトリの置き場所 (`my.user.name`、`my.dotfiles.path`)。ほかのモジュールはここから引く |
| `nixos/modules/home.nix` | ユーザー設定: ホームからこのリポジトリへのリンク (Home Manager) |
| `nixos/modules/secrets.nix` | 秘密の配置 (sops-nix) |
| `nixos/modules/defaults.nix` | どの機体にも引き継ぐ既定の選択 (セッションとシェル) |
| `nixos/modules/sessions.nix` | セッション (Plasma / Hyprland) と Hyprland のシェルの選択肢 (`my.sessions.*`) |
| `nixos/modules/remote-desktop.nix` | リモートデスクトップの受け側: wayvnc、Sunshine、Hyprland 自動ログイン (既定で有効) |
| `nixos/hosts/<ホスト名>/` | その PC 固有: ハードウェア、ユーザー名、既定から外すセッション、オプトインのモジュール |
| `nixos/hosts/_template/` | 新しいホストのひな形。`install.sh` が使う |

機体ごとに変わる値はホスト側 (`nixos/hosts/<ホスト名>/default.nix`) だけに書く:

- `my.user.name`、`my.dotfiles.path` — ユーザー名と、このリポジトリの置き場所
- `my.jisKeyboardIds` — JIS として扱うキーボードの keyd ID。空なら keyd は無効
- `my.steamDesktopScaling` — Steam の UI 倍率。未指定なら素の Steam
- `my.lanSubnet` — 自宅 LAN にサービスを公開する場合の範囲

セッションと Hyprland のシェルは、どの機体でも同じものが既定で入る
(`nixos/modules/defaults.nix`): Plasma と Hyprland、シェルは capsule / ilyamiro /
Meridian。新しい機体でも何も書かずにこの構成になる。外したい機体だけ、その機体の
`nixos/hosts/<ホスト名>/default.nix` に書く:

```nix
my.sessions.plasma.enable = false;                    # Plasma を入れない
my.sessions.hyprland.shells.meridian.enable = false;  # Meridian を入れない
my.sessions.default = "hyprland";                     # SDDM の既定。未指定なら plasma
```

外したセッションやシェルの専用パッケージとサービスは入らない。

同じ `defaults.nix` で、自宅 LAN の範囲、JIS キーボードの ID、Steam の倍率も
既定で入る。リモートデスクトップの受け側 (`modules/remote-desktop.nix`: wayvnc、
Sunshine、SDDM から Hyprland への自動ログイン) も既定で有効で、受け側にしない機体は
`my.remoteDesktop.enable = false;` と書く。

引き継がれないのは、その機体のハードウェアや役割そのものだけで、
`nixos/hosts/<ホスト名>/` に置く: カーネルパラメーター、CPU に合わせた性能調整、
ホームサーバー (`hosts/nixos/homeserver.nix`。1 台だけが担い、その機体の Tailscale
アドレスに結び付いている)。

### 秘密 (SSH 鍵、API キー、トークン)

秘密は age で暗号化して git に入れてある (sops-nix)。システムを有効化すると
復号され、ユーザーのホームに配置される。Tailscale も他の PC も要らない。

| 名前 | 配置先 | 備考 |
|---|---|---|
| `ssh_id_ed25519`、`ssh_id_ed25519_pub` | `~/.ssh/id_ed25519`、`.pub` | |
| `ssh_config` | `~/.ssh/config` | |
| `ssh_known_hosts` | `~/.ssh/known_hosts` | 無い場合だけコピー (ssh が追記するため) |
| `weather_env` | `~/.config/hypr/scripts/quickshell/calendar/.env` | 天気ウィジェットの API キー。`~/.config/hypr` は作業コピーへのリンクなので、実体は作業コピー側に置かれる (`.gitignore` 済み) |
| `github_token` | `/run/secrets/github_token` | `install.sh` が `gh auth login --with-token` で登録 |

一覧と配置先の定義は `nixos/secrets/manifest.nix` だけにある。配置先は
`/run/secrets/<名前>` へのリンクで、所有者はログインユーザー、モードは 0600。同じ場所に
別の中身のファイルが既にあった場合は `<名前>.pre-sops` として残る。

復号に使う age の秘密鍵はリポジトリには無く、1Password にある
(既定: アカウントの既定の vault、アイテム `dotfiles-sops-age-key`、フィールド `password`。
`targets.sh` の `SOPS_OP_*` で変更する)。各 PC には `/var/lib/sops-nix/key.txt`
として root だけが読める形で置く。

```sh
./secrets.sh unlock            # 1Password から鍵を取り出して置く (install.sh が実行する)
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
rsync で直接運ぶ。

```sh
./fetch-assets.sh <ホスト名>    # その PC から SSH (Tailscale SSH) 経由で取得
./fetch-assets.sh -n <ホスト名> # 何がコピーされるかだけ表示
./fetch-assets.sh /mnt/backup  # マウントしたホームディレクトリのコピーから
```

再実行しても差分だけが転送され、手元のファイルは消えない。取得元に届かない
場合、qylock のテーマは上流リポジトリの固定コミットから取得する。

## 使い方

### ライスを書き換える

`~/.config/hypr` などはこのリポジトリの作業コピーへのリンクなので、どちらで
編集しても同じファイルで、保存した時点で反映される。GUI (EasyEffects、fcitx5
など) が書き換えた結果も作業コピーに現れる。残したい変更は `git diff` で確認して
コミットする。

### 別の rice・設定を試す (ブランチ運用)

- `main` = 今動いている構成。ブランチを切って試行し、戻すときは `main`
- ブランチを切り替えると、リンク先の中身がそのまま入れ替わる
  (セッションの再起動で確認)。`config/` の直下にディレクトリが増減する
  ブランチでは、切り替えたあとに再適用する (上の「構成を変えたあとの再適用」)

```sh
git switch -c rice/hypr-next       # 実験開始
# ... 編集、コミット ...
git switch main                    # 気に入らなければ丸ごと戻す
```

### Hyprland プロファイル切替 (ブランチ不要、ツリー内)

capsule / ilyamiro / meridian は同じツリー内のプロファイルで、
`config/hypr/shell_profile.lua` が選ぶ。切替は `hypr-shell-profile <名前>`
(`home/.local/bin/`)。

### 機体ごとのファイル (モニター配置)

`hypr/monitors.lua` など nwg-displays が書くファイルは機体ごとに違うので、
`machines/<ホスト名>/config/` に置く。`config/hypr/` の同名のファイルは追跡せず、
適用のときに `machines/<ホスト名>/` へのリンクになる。保存したものが無い新しい
機体では、セッションが起動できるよう空の `monitors.lua` が作られる。その機体の
配置を残すには:

```sh
mkdir -p machines/$(hostname)/config/hypr
mv config/hypr/monitors.* config/hypr/workspaces.conf machines/$(hostname)/config/hypr/
git add machines && nixos-rebuild switch --flake ~/dotfiles/nixos --sudo
```

### 今の PC をこの方式へ移す (1回だけ)

rsync でコピーしていた頃の PC では、`~/.config/hypr` などが実ディレクトリとして
残っている。最初の適用のとき、Home Manager はそれらを消さずに `<名前>.pre-hm`
へ退避してからリンクを張る。退避されたものには、追跡していない実行時の生成物
(`generated/`、選択中の壁紙へのリンク、qylock のテーマなど) も含まれるので、
作業コピーに無いファイルだけを戻す:

```sh
for old in ~/.config/*.pre-hm ~/.local/share/*.pre-hm ~/.local/share/*/*.pre-hm; do
  [ -d "$old" ] && cp -an "$old/." "${old%.pre-hm}/"   # 既にあるファイルは上書きしない
done
git -C ~/dotfiles status   # 追跡外で増えたものを確認
```

問題が無いことを確かめたら `.pre-hm` を消す。

## 方針

- 作業コピーが一次。ホームはそこへのリンクで、コピーは作らない
- `main` は動いている構成。試作中の rice はブランチに置く (例: `rice/horizon`)
- ユーザー名、ホスト名、ホームのパスは共通部分に書かない。機体ごとの値は
  `nixos/hosts/<ホスト名>/` と `machines/<ホスト名>/` だけに置く
- `*backup*` / `*.bak` は git の履歴で代替するため追跡しない
- `.env` などの秘密は平文では追跡しない。引き継ぐものは `nixos/secrets/` に暗号化して入れる
