# 通しテストの記録

基準は [CRITERIA.md](CRITERIA.md)。実行は `tests/e2e/run.sh`。

## 移行後 (コミット 8c4ab11)

どちらもリポジトリに登録していないユーザー名・ホスト名の空の VM。1 コマンドは
14 分で終了コード 0 (この回線での時間)。

| ID | tester@e2evm | hanako@kiri-02 (先に置いたファイルあり) |
|---|---|---|
| A1 | PASS | PASS |
| A2 | PASS | PASS |
| B1 | PASS | PASS |
| B2 | PASS | PASS |
| B3 | PASS | PASS |
| B4 | PASS | PASS |
| B5 | PASS | PASS |
| B6 | PASS | PASS |
| B7 | PASS | PASS |
| C1 | PASS | PASS |
| C2 | PASS | PASS |
| C3 | PASS | PASS |
| C4 | PASS | PASS |
| C5 | PASS | PASS |
| C6 | PASS | PASS |
| D1 | PASS | PASS |
| D2 | PASS | PASS |
| D3 | PASS | PASS |
| D4 | PASS | PASS |
| D5 | PASS | PASS |
| E1 | PASS | PASS |
| F1 | PASS | PASS |
| F2 | PASS | PASS |
| F3 | PASS | PASS |
| F4 | PASS | PASS |
| G1 | PASS | PASS |

G1 は先にファイルを置いた回だけが対象 (もう一方は対象外として PASS 表示)。

テストでの置き換え (本物を使えないもの):

- `gh auth login && gh repo clone` → ハーネスが用意した写しからの `git clone`。`gh` はダミーのトークンを受け取るだけの代役
- 1Password の `op` → ダミーの age 鍵を返す代役
- `nixos/secrets/secrets.yaml` → ダミーの秘密をダミーの鍵で暗号化したもの (`./secrets.sh capture` で作成)
- sudo はパスワードなし

このテストが確かめていないこと:

- Hyprland のセッションを実際に起動すること (VM に GPU が無い)。確かめたのは、
  SDDM が動いていて Hyprland のセッション定義を読める状態にあることまで
- 本物の GitHub と 1Password へのサインイン
- 壁紙などの大きなファイルの取得 (`fetch-assets.sh`) と Tailscale へのログイン
  (どちらも 1 コマンドの外の手作業)

### 途中の実行で見つかったもの

| 実行 | 結果 | 見つかったこと | 対処 |
|---|---|---|---|
| tester@e2evm 1 回目 | 22/25 | C5: `home/.config/starship.toml` (相対リンク) をリンクすると、作業コピーの中で解決されて壊れる | リンクとして追跡しているものは同じリンクをホームに作る |
| | | B5: Plasma を入れないホストで `hyprland.desktop` がシステムのパスに出ない | `sessions.nix` で `/share/wayland-sessions` をリンク対象にした |
| | | F1: README にテスト用の名前を書いていた | README から削除 |
| tester@e2evm 2 回目 | 24/25 | B5 に足した SDDM 側の確認が、見るファイルを誤っていた (`/etc/sddm.conf` ではなく `/etc/sddm.conf.d/`)。検査側の誤り | 検査を修正 (基準の文言も合わせた) |

## 移行前の main (コミット 0c1a769)

README の 1 コマンド (`setup.sh`)、ユーザー `munaoka` の VM。5 分で停止:

```
error: hash mismatch in fixed-output derivation '…-c5253968b4b2d9fc599c1636b0e295ff32aab52b.patch.drv':
         specified: sha256-MqKHH/n45kJpiCQBwo2Sb3J9joSP9L4GO6XEvM/OPYA=
            got:    sha256-ddXxtS4V2D/5RoNHER1IzguRUhbuHfpnHzLwODQmQAU=
error: Cannot build '…-niri-26.04.drv'.
```

niri に当てるパッチの取得ハッシュが誤っていて、システムがビルドできない。以降の
手順 (切替、`~/.config` への配置、鍵の取得) は何も行われない。

| ID | 結果 | 詳細 |
|---|---|---|
| A1 | FAIL | README のコマンドに含まれる 'gh auth login' は対話式 (テストでは手元の写しからの clone に置き換えた); |
| A2 | FAIL | exit code 1 after 5 min: error: Cannot build '/nix/store/ks9w05wz652ms0ly7bqja56vmshw99hh-nixos-system-e2evm-26.11.20260719.241313f.drv'.        Reaso… |
| B1 | FAIL | graphical.target not reached in 10 min: inactive |
| B2 | FAIL | running /nix/store/a5gpg77fnniljdqx9amnm2qr45z0mxf1-nixos-system-nixos-26.11pre-git, expected /nix/store/yznfsl6bi9xx3wr64d9nixblv25i845h-nixos-system… |
| B3 | FAIL | hostname is nixos, expected e2evm |
| B4 | PASS | none failed (running) |
| B5 | FAIL | no /run/current-system/sw/share/wayland-sessions/hyprland.desktop |
| B6 | FAIL | quickshell is not in munaoka's PATH |
| B7 | PASS | munaoka exists, in wheel, password set |
| C1 | FAIL | 174 of 174 files missing or different under /home/munaoka/.config/hypr: ilyamiro/matugen/templates/qs_colors.json.template; ilyamiro/matugen/config.to… |
| C2 | FAIL | no ~/.config/hypr/monitors.lua |
| C3 | FAIL | cava: 8 of 8 files missing or different under /home/munaoka/.config/cava: shaders/eye_of_phi.frag; shaders/winamp_line_style_spectrum.frag; shaders/no… |
| C4 | FAIL | ukishima: 106 of 106 files missing or different under /home/munaoka/.local/share/quickshell/ukishima: README.md; Pill.qml; modules/decoration.lua; Sin… |
| C5 | FAIL | 8 of 8 files missing or different under /home/munaoka: .gtkrc-2.0; .config/starship.toml; .config/systemd/user/swaync.service; .bashrc; .profile; not … |
| C6 | FAIL | ~/.config/hypr/hyprland.lua is missing or not writable by munaoka () |
| D1 | FAIL | missing: ~/.ssh/id_ed25519; missing: ~/.ssh/id_ed25519.pub; missing: ~/.ssh/config; missing: ~/.ssh/known_hosts; missing: ~/.config/hypr/scripts/quick… |
| D2 | FAIL | missing: ~/.ssh/id_ed25519; missing: ~/.ssh/id_ed25519.pub; missing: ~/.ssh/config; missing: ~/.ssh/known_hosts; missing: ~/.config/hypr/scripts/quick… |
| D3 | FAIL | ssh-keygen: /home/munaoka/.ssh/id_ed25519: No such file or directory |
| D4 | PASS | no dummy secret plaintext in /nix/store |
| D5 | PASS | no decryption key on disk |
| E1 | FAIL | update command failed: cd ~/dotfiles && ./setup.sh e2evm: setup: git is needed: run inside 'nix-shell -p git' |

A〜E の 21 項目中 17 が不合格。合格の 4 つは「何も入っていない」ための合格。
ユーザー名が `munaoka` でない VM では、`setup.sh` は冒頭で
`log in as 'munaoka'` と表示して止まる。
