# dotfiles

NixOS のシステム構成とユーザーのデスクトップ設定をまとめたリポジトリ。
ホスト: `nixos` (AMD, systemd-boot, stateVersion 26.05, 4K@120Hz + 1024x600)。

## レイアウト

| パス | 実体 | 管理対象 |
|---|---|---|
| `nixos/` | `/etc/nixos` のコピー | flake (下の「NixOS 構成」を参照) |
| `config/hypr/` | `~/.config/hypr` | Hyprland rice (Lua + Quickshell)。現在アクティブなプロファイルは `ilyamiro.lua` |
| `config/niri/` | `~/.config/niri` | Niri + Noctalia v5 (cfg/*.kdl 分割構成) |
| `config/noctalia/` | `~/.config/noctalia` | Noctalia シェル本体設定 |
| `config/kitty/` | `~/.config/kitty` | 端末テーマ (transparency include) |
| `config/` その他 | `~/.config/*` | kanshi, fcitx5, fontconfig, gtk-3.0/4.0, qt6ct, easyeffects の EQ プリセット, environment.d |
| `home/.gtkrc-2.0` | `~/.gtkrc-2.0` | GTK2 テーマ |

## NixOS 構成

| パス | 内容 |
|---|---|
| `nixos/flake.nix` | 入力のピン留めとホスト一覧 (`hosts = [ ... ]`) |
| `nixos/modules/` | 全ホスト共通のデスクトップ構成。`default.nix` が共通セットを import する |
| `nixos/modules/remote-desktop.nix` | オプトイン: Tailscale SSH、wayvnc、Sunshine、Hyprland 自動ログイン |
| `nixos/hosts/nixos/` | この PC 固有: ハードウェア、性能調整、ホームサーバー、JIS キーボード ID、Steam 倍率 |
| `nixos/hosts/_template/` | 新しいホストのひな形 (デスクトップのみ) |
| `nixos/patches/` | パッケージへ当てるパッチ |

機体ごとに変わる値はホスト側で指定する:

- `my.jisKeyboardIds` — JIS として扱うキーボードの keyd ID。空なら keyd は無効
- `my.steamDesktopScaling` — Steam の UI 倍率。未指定なら素の Steam

### 新しいPCを追加する

新しい PC に NixOS を最小構成でインストールした後、その PC 上で:

```sh
nix-shell -p git gh
gh auth login                                  # private リポジトリのため
git clone https://github.com/Udon0729/dotfiles ~/dotfiles
cd ~/dotfiles/nixos
cp -r hosts/_template hosts/<ホスト名>
cp /etc/nixos/hardware-configuration.nix hosts/<ホスト名>/
# hosts/<ホスト名>/default.nix の hostName と stateVersion を埋める
#   (stateVersion はインストーラーが作った /etc/nixos/configuration.nix の値)
# flake.nix の hosts に "<ホスト名>" を足す
git add -A
sudo nixos-rebuild boot --flake .#<ホスト名>   # 再起動後に有効になる
```

その後 `./deploy.sh` でユーザー設定 (`~/.config`) を反映する。モニター構成
(`hypr/monitors.lua`, `niri/monitor.kdl`, kanshi) は機体ごとに作り直す。
API キーなどの `.env` は追跡していないので手で置く。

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

対象の絞り込み: `./deploy.sh hypr kitty`、`./deploy.sh nixos` (sudo)。
nwg-displays / Noctalia 所有の生成ファイル (monitors.lua, monitor.kdl,
noctalia.kdl) はデフォルトでライブ側を保持。`--force` で上書き可能。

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

- ライブ側 (`/etc/nixos`, `~/.config`) が一次。`sync.sh` で repo へ取り込んでからコミットする
- `*backup*` / `*.bak` は git の履歴で代替するため追跡しない
- 生成物 (monitors.lua, monitor.kdl, noctalia.kdl など) は nwg-displays / Noctalia が書き換えるため、コミット前に diff を確認する
