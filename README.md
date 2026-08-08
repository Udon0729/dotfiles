# dotfiles

NixOS のシステム構成とユーザーのデスクトップ設定をまとめたリポジトリ。
ホスト: `nixos` (AMD, systemd-boot, stateVersion 26.05, 4K@120Hz + 1024x600)。

## レイアウト

| パス | 実体 | 管理対象 |
|---|---|---|
| `nixos/` | `/etc/nixos` のコピー | flake, configuration.nix, ilyamiro-shell.nix, patches/ |
| `config/hypr/` | `~/.config/hypr` | Hyprland rice (Lua + Quickshell)。現在アクティブなプロファイルは `ilyamiro.lua` |
| `config/niri/` | `~/.config/niri` | Niri + Noctalia v5 (cfg/*.kdl 分割構成) |
| `config/noctalia/` | `~/.config/noctalia` | Noctalia シェル本体設定 |
| `config/kitty/` | `~/.config/kitty` | 端末テーマ (transparency include) |
| `config/` その他 | `~/.config/*` | kanshi, fcitx5, fontconfig, gtk-3.0/4.0, qt6ct, easyeffects の EQ プリセット, environment.d |
| `home/.gtkrc-2.0` | `~/.gtkrc-2.0` | GTK2 テーマ |

## セッション構成

- **Plasma 6**: 常設の退避先。SDDM(X11) の既定セッション
- **Niri 26.04**: max-bpc バックポート込み、Noctalia v5 シェル
- **Hyprland 0.55.4**: Lua 設定、hyprspace パッチ済み。`shell_profile.lua` がプロファイルを選択 (現在 `ilyamiro`)

## 使い方

システム再構築 (nixos/ を変更した場合):

```sh
sudo rsync -a --exclude='*backup*' --exclude='result' nixos/ /etc/nixos/
sudo nixos-rebuild switch --flake /etc/nixos#nixos
```

ライブ設定を取り込み直す (GUI で弄った後):

```sh
./sync.sh   # その後 git add / commit
```

## 方針

- ライブ側 (`/etc/nixos`, `~/.config`) が一次。`sync.sh` で repo へ取り込んでからコミットする
- `*backup*` / `*.bak` は git の履歴で代替するため追跡しない
- 生成物 (monitors.lua, monitor.kdl, noctalia.kdl など) は nwg-displays / Noctalia が書き換えるため、コミット前に diff を確認する
