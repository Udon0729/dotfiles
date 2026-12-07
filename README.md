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

## NixOS 構成

| パス | 内容 |
|---|---|
| `nixos/flake.nix` | 入力のピン留めとホスト一覧 (`hosts = [ ... ]`) |
| `nixos/modules/` | 全ホスト共通のデスクトップ構成。`default.nix` が共通セットを import する |
| `nixos/modules/sessions.nix` | セッション (Plasma / Hyprland / Niri) と Hyprland のシェルの選択肢 (`my.sessions.*`) |
| `nixos/modules/remote-desktop.nix` | オプトイン: Tailscale SSH、wayvnc、Sunshine、Hyprland 自動ログイン |
| `nixos/hosts/nixos/` | この PC 固有: ハードウェア、性能調整、ホームサーバー、JIS キーボード ID、Steam 倍率 |
| `nixos/hosts/_template/` | 新しいホストのひな形 (デスクトップのみ) |
| `nixos/patches/` | パッケージへ当てるパッチ |

機体ごとに変わる値はホスト側で指定する:

- `my.jisKeyboardIds` — JIS として扱うキーボードの keyd ID。空なら keyd は無効
- `my.steamDesktopScaling` — Steam の UI 倍率。未指定なら素の Steam

セッションと Hyprland のシェルもホストごとに選ぶ (`nixos/modules/sessions.nix`)。
既定はすべて無効で、有効にしたものの専用パッケージとサービスだけが入る
(Niri を選ばなければ Niri と Noctalia は取得もされない):

```nix
my.sessions = {
  plasma.enable = true;              # Plasma 6
  niri.enable = true;                # Niri + Noctalia
  hyprland = {
    enable = true;
    shells.capsule.enable = true;    # Ukishima。ほかに ilyamiro / meridian / horizon
  };
  # default = "hyprland";            # SDDM の既定。未指定なら plasma、hyprland、niri の順
};
```

ひな形は Hyprland + capsule だけ、`nixos` は Plasma / Niri / Hyprland
(capsule、ilyamiro、meridian) を有効にしている。`remote-desktop.nix` は Hyprland が前提。

### 新しいPCを追加する (1コマンド)

前提: 新しい PC に NixOS を UEFI でインストールし、ユーザー `munaoka` でログイン
していること。その PC 上で次を実行する:

```sh
nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/setup.sh <ホスト名>'
```

`setup.sh <ホスト名>` が順に行うこと (途中で止まっても再実行できる):

1. `nixos/hosts/<ホスト名>/` をひな形とその PC のハードウェア設定から作る
2. システムをビルドして切り替え、`/etc/nixos` にも反映する
3. Tailscale に参加する (初回はブラウザでログイン)
4. ユーザーセッションを反映する: `~/.config`、ホームのファイル、Ukishima シェル、
   qylock、アイコン、セッションの初期状態 (壁紙やテーマの選択)
5. 壁紙、qylock のテーマ、SSH 鍵と設定、天気ウィジェットの API キーを
   `nixos` から Tailscale SSH 経由で取得する

終わったら再起動し、ログイン画面のセッション選択で Hyprland を選ぶ。

残る手作業:

- モニター配置: nwg-displays で配置してから `./sync.sh` → コミット
  (`machines/<ホスト名>/` に保存される)
- 新しいホストのコミットと push

`./setup.sh <ホスト名> --build-only` は、ホスト定義の作成とビルドだけを行い、
システムには何も反映しない。

### git に入れないもの (壁紙、qylock のテーマ、SSH 鍵、API キー)

大きなアセット (`targets.sh` の `ASSET_DIRS`) と秘密のファイル (`SECRET_FILES`:
`~/.ssh` の鍵と config、天気ウィジェットの `.env`) は git には入れず、持っている
PC から rsync で直接運ぶ (取得元は `ASSET_HOST`)。秘密のファイルは手元に無い
場合だけコピーし、既にある鍵は置き換えない。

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
- `.env` などの秘密情報は追跡しない (`sync.sh` / `deploy.sh` も触らない)
