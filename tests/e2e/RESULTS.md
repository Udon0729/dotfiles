# 通しテストの記録

基準は [CRITERIA.md](CRITERIA.md)。実行は `tests/e2e/run.sh`。

## 公開の bootstrap.sh と 1Password 1 回にした回 (コミット 0a90968)

- 対象: `0a90968` (Hand over from one public bootstrap command; 1Password is the only sign-in)
- 流れ: `install`、VM のユーザー `tester`、ホスト名 `e2evm`
- コマンド: `curl -fsSL https://raw.githubusercontent.com/Udon0729/dotfiles/main/bootstrap.sh | bash`
- テストでの置き換え:
  - README の bootstrap URL -> `curl` の代役がテスト対象のコピーの bootstrap.sh を返す。DOTFILES_REPO は VM の中の bare リポジトリ (clone も push の先もそこ)
  - 1 コマンドの実行中の gh -> 呼ばれてもトークンを渡さないだけの代役 (この流れでは GitHub のサインインは無い)。再起動後の検査 (I1-I3) は本物の gh
  - GitHub の API (I2 の gh auth status だけ) -> ダミーのトークンにだけ 200 を返す代役
  - tailscale (1 コマンドの実行中) -> 呼ばれたことを記録する代役。auth key で `up` する。本物の tailnet にはログインしない
  - 大きなファイルの取得元 -> ダミーのファイルを置いたディレクトリ (DOTFILES_ASSET_SOURCE)。tailnet 上の機体からの取得ではない
  - 1Password の `op` -> ダミーの age 鍵と、ダミーの Tailscale auth key を返す代役。1 回のサインインで両方を読む
  - nixos/secrets/secrets.yaml -> ダミーの秘密をダミーの鍵で暗号化したもの (./secrets.sh capture で作成)
  - sudo -> パスワードなし (ハーネスは入力できない)

| ID | 結果 | 詳細 |
|---|---|---|
| A1 | PASS | one command, no input asked |
| A2 | PASS | exit 0 in 18 min |
| B1 | PASS | graphical.target active |
| B2 | PASS | /nix/store/63pc9azcs72idk1nvmdjl0mfbncx0qws-nixos-system-e2evm-26.11.20260719.241313f |
| B3 | PASS | e2evm |
| B4 | PASS | none failed (running) |
| B5 | PASS | hyprland.desktop in the system path and in SDDM's /nix/store/2cykbyvvb047ynxj5qwn00j2pa1c3qnr-desktops/share/wayland-sessions; display-manager active |
| B6 | PASS | /run/current-system/sw/bin/quickshell |
| B7 | PASS | tester exists, in wheel, password set |
| C1 | PASS | 172 files |
| C2 | PASS | present |
| C3 | PASS | 12 directories |
| C4 | PASS | ukishima: 106 files state: 7 files |
| C5 | PASS | 28 files |
| C6 | PASS | hyprland.lua is writable by tester |
| D1 | PASS | 5 files match the dummies |
| D2 | PASS | owners and modes as required |
| D3 | PASS | private key usable, matches .pub |
| D4 | PASS | no dummy secret plaintext in /nix/store |
| D5 | PASS | key file is root-only |
| E1 | PASS | update command succeeded; B2, C1, D1 still hold |
| F1 | PASS | all other criteria pass as tester@e2evm |
| F2 | PASS | no 'munaoka' outside nixos/hosts and machines |
| F3 | PASS | nothing assumes the host name nixos |
| F4 | PASS | nothing in the home or /etc names munaoka |
| G1 | PASS | not exercised in this run (no files were placed beforehand) |
| H1 | PASS | 2.1.341 (Claude Code) (the published latest) |
| H2 | PASS | opencode v2.5.1 (the published latest) |
| H3 | PASS | codex-cli 0.171.0; codex-update present and names no fixed place |
| H4 | PASS | wrangler: 4.173.0; cf: 1.0.0 |
| H5 | PASS | the hook works, and Claude Code, Codex and OpenCode all refuse the command |
| H6 | PASS | wayluse runs; wayluse.service is wanted by graphical-session.target |
| H7 | PASS | claude-code-launcher: interpreter /etc/agent-launchers/musl/lib/ld-musl-x86_64.so.1; opencode-launcher: interpreter /etc/agent-launchers/glibc/lib/ld-linux-x86-64.so.2; |
| H8 | PASS | all 12 commands found (1587 commands in PATH) |
| I1 | PASS | gh auth token and git credential fill both return the dummy token (/run/current-system/sw/bin/gh) |
| I2 | PASS | gh auth status: exit 0 against the stand-in API (Logged in to github.com account e2e-dummy (GH_TOKEN)) |
| I3 | PASS | the dummy token is in no file under the home or /nix/store |
| J1 | PASS | the one command ran 'tailscale up' (stand-in) |
| J2 | PASS | 7 files |
| J3 | PASS | one setting in targets.sh, empty by default: the tailnet is searched |
| K1 | PASS | 11 units present, every ExecStart executable |
| L1 | PASS | claude, opencode, wrangler and cf were installed by the one command |
| L2 | PASS | committed, and pushed to the origin as refs/heads/main |
| L3 | PASS | the command's output lists nothing left to do by hand |
| L4 | PASS | current-wallpaper -> Pictures/Wallpapers/SaneAspect-Reconstruction/01-utility-lines.jpg (made when the session started) |
| M1 | PASS | not exercised in this run (flow 'install' installs once) |

不合格: 0 / 46

この回のあとに bootstrap.sh の引用処理 (空白入りのパス、git の無い機体)、
install.sh の最後の表示、CRITERIA の I 節を直した。どれもこの結果の対象を
変えない (引用処理は手元で、空白入りのパスと、git の無い nix-shell 経由を
別に確認した)。

## 手で入れていたツール、gh、Tailscale と資産、Meridian、install.sh だけで済ませる (コミット 7d7e8ca)

基準 H〜M を足した回 (CRITERIA.md)。基準はどれも実装より先にコミットした
(18bb54c、4ff4525、4bddcc0)。3 つの VM はどれもリポジトリに登録していない
ユーザー名・ホスト名。1 コマンドは 17〜19 分で終了コード 0。46 項目すべて合格。

| ID | tester@e2evm | hanako@kiri-02 (先に置いたファイルあり) | taro@momiji (流れ upgrade) | 基準 H〜J を足した時点 (18bb54c、実装は main のまま) |
|---|---|---|---|---|
| A1 | PASS | PASS | PASS | PASS |
| A2 | PASS | PASS | PASS | PASS |
| B1 | PASS | PASS | PASS | PASS |
| B2 | PASS | PASS | PASS | PASS |
| B3 | PASS | PASS | PASS | PASS |
| B4 | PASS | PASS | PASS | PASS |
| B5 | PASS | PASS | PASS | PASS |
| B6 | PASS | PASS | PASS | PASS |
| B7 | PASS | PASS | PASS | PASS |
| C1 | PASS | PASS | PASS | FAIL |
| C2 | PASS | PASS | PASS | PASS |
| C3 | PASS | PASS | PASS | PASS |
| C4 | PASS | PASS | PASS | PASS |
| C5 | PASS | PASS | PASS | PASS |
| C6 | PASS | PASS | PASS | PASS |
| D1 | PASS | PASS | PASS | PASS |
| D2 | PASS | PASS | PASS | PASS |
| D3 | PASS | PASS | PASS | PASS |
| D4 | PASS | PASS | PASS | PASS |
| D5 | PASS | PASS | PASS | PASS |
| E1 | PASS | PASS | PASS | FAIL |
| F1 | PASS | PASS | PASS | FAIL |
| F2 | PASS | PASS | PASS | PASS |
| F3 | PASS | PASS | PASS | FAIL |
| F4 | PASS | PASS | PASS | PASS |
| G1 | PASS | PASS | PASS | PASS |
| H1 | PASS | PASS | PASS | FAIL |
| H2 | PASS | PASS | PASS | FAIL |
| H3 | PASS | PASS | PASS | FAIL |
| H4 | PASS | PASS | PASS | FAIL |
| H5 | PASS | PASS | PASS | FAIL |
| H6 | PASS | PASS | PASS | FAIL |
| H7 | PASS | PASS | PASS | FAIL |
| H8 | PASS | PASS | PASS | FAIL |
| I1 | PASS | PASS | PASS | FAIL |
| I2 | PASS | PASS | PASS | FAIL |
| I3 | PASS | PASS | PASS | PASS |
| J1 | PASS | PASS | PASS | FAIL |
| J2 | PASS | PASS | PASS | FAIL |
| J3 | PASS | PASS | PASS | FAIL |
| K1 | PASS | PASS | PASS | (基準がまだ無い) |
| L1 | PASS | PASS | PASS | (基準がまだ無い) |
| L2 | PASS | PASS | PASS | (基準がまだ無い) |
| L3 | PASS | PASS | PASS | (基準がまだ無い) |
| L4 | PASS | PASS | PASS | (基準がまだ無い) |
| M1 | PASS | PASS | PASS | (基準がまだ無い) |

右端の列は、基準 H〜J を足しただけ (実装は当時の main、ad8c499) のコミットでの
結果で、足した基準が実装の前は通らなかったことの記録。C1・E1・F3 は当時の main
自体の不合格で (下の「見つかったこと」)、この回で直した。

確かめた中身 (tester@e2evm の値):

- H1 `claude --version` → 2.1.339、H2 `opencode --version` → 2.4.6。どちらも VM が
  配布元から取得し、その時点で配布元が latest としていた版と一致
- H3 codex-cli 0.171.0、H4 wrangler 4.171.1 / cf 1.0.0-rc.9 (npm から VM が取得)
- I1・I2 再起動後、構成が入れた本物の gh で `gh auth token`、`git credential fill`、
  `gh auth status` (終了コード 0)
- L2 ホスト定義はコミットされ、取得元の main に push されていた
- M1 `f99f22d` で 1 回目 → 再起動 → 当時の `set-wallpaper --restore` (一度ログイン
  した状態) → ホスト定義は未コミット、`current-wallpaper` は書き換わった状態で
  `git pull` → `./install.sh` が終了コード 0

テストでの置き換え (本物を使えないもの):

- `gh auth login && gh repo clone` → ハーネスが用意した写しを VM の中の bare
  リポジトリに置き、そこからの `git clone` (push の先もそこ)
- 1 コマンドの実行中の gh → 「サインイン済み」と答えるだけの代役。再起動後の
  検査は本物の gh
- GitHub の API (I2 の `gh auth status` だけ) → ダミーのトークンにだけ 200 を
  返す代役
- `tailscale` (1 コマンドの実行中) → 呼ばれたことを記録する代役
- 大きなファイルの取得元 → ダミーのファイルを置いたディレクトリ
  (`DOTFILES_ASSET_SOURCE`)
- 1Password の `op`、`secrets.yaml`、sudo のパスワード → 前回と同じ。`upgrade` の
  2 回目だけ、ダミーのパスワードを本物の sudo に入力する代役

VM の外で、本物で確かめたこと (今の機体の上、一時ディレクトリの中だけ。機体の
設定は変えていない):

- gh のラッパー: 空の設定、セッションバスなし、`/run/secrets/github_token` の
  本物のトークンだけで `gh auth status` が終了コード 0 (`Logged in … (GH_TOKEN)`)、
  `git credential fill` もトークンを返す
- 原因の再現: 本物の gh、本物の gnome-keyring、本物の GitHub。鍵束のある
  セッションで `gh auth login` するとログイン元は `keyring` になり、`hosts.yml` に
  トークンは書かれない。その鍵束を持たない別のセッションでは `gh auth status` が
  `The token in default is invalid` で終了コード 1

このテストが確かめていないこと:

- 本物の tailnet へのログイン (`tailscale up`) と、tailnet 上の機体を探して
  そこから取得する経路。探索の部分は代役の `tailscale` と `ssh` を使った手元の
  実行でしか確かめていない
- 本物の GitHub への push (ホスト定義)。確かめたのは VM の中の bare リポジトリ
  への push と、受け付けられないときに `host/<ホスト名>` へ切り替わること (後者は
  手元の一時リポジトリで)
- オーナーの新しい機体で、gh のトークンが実際にどの鍵束に入っていたか
- Wayluse のデーモン、Meridian のユニットを実際のセッションで起動すること
  (確かめたのは、ユニットがあり、実行ファイルが存在すること)
- qylock のテーマを上流から取得する経路 (取得元に届かないとき。以前からの動作)
- Claude Code、Codex、wrangler へのログイン (機体間でコピーできない)

### 途中の実行で見つかったこと

| 実行 | 結果 | 見つかったこと | 対処 |
|---|---|---|---|
| 基準だけのコミット (18bb54c) | 23/40 | C1・E1: リモートデスクトップ (自動ログイン) が既定になって VM でもセッションが起動し、追跡しているリンク `config/hypr/capsule/current-wallpaper` を書き換えた | セッションはリンクを `~/.local/state/hyprland-<シェル>/` に置く。追跡しているファイルは消さない (消すと、書き換え済みの機体で `git pull` が止まる) |
| | | F3: README に `hosts/nixos/homeserver.nix` | 書き方を直した |
| | | 再起動後の検査の後半で 9p の読み出しが `メモリを確保できません` | 9p のメッセージの大きさを 1 MiB から 256 KiB に (ハーネス) |
| | | gh: install.sh が切替後に PATH の先頭を差し替えるので、代役ではなく本物の gh が使われ、ダミーのトークンでの登録が失敗した。狙った分岐は VM では通っていない | 原因は VM の外で本物を使って再現した (上)。install.sh は PATH の後ろに足す形に |
| tester@e2evm (6382e30) | 35/41 | H2・H7: opencode が起動時にコアダンプ。patchelf で rpath も足すと、パスの長さによって壊れる (長さを変えた 16 通りで確認。ローダーだけの書き換えは全部動く)。今の機体の `opencode-update` も同じ作りだった | ローダーだけを書き換える |
| taro@momiji `upgrade` 1 回目 | 中断 | 古い main のビルド中に Spotify の配布サーバーが 504 | 変更なし (外部の一時的な失敗)。取り直した |
| taro@momiji `upgrade` 2 回目 | 中断 | 引き継いだ機体には sshd が無く、ハーネスが 2 回目のコマンドを送れなかった | 機体を再起動し、機体自身に実行させる (`guest/step.sh`) |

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
