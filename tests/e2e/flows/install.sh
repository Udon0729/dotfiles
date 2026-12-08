# Flow "install": the one command at the top of the README, run on the new
# machine by its user.
#
#   nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/install.sh'
#
# Two things in it cannot be the real ones in a test, and are replaced:
#   - GitHub: the clone comes from the harness's copy of the commit, and
#     while the command runs `gh` is a stand-in that is already signed in,
#     as it is after the README's `gh auth login`. That sign-in is not on
#     disk, like one kept in a desktop keyring the next boot cannot open.
#     After the reboot the checks use the real gh.
#   - 1Password: `op` is a stand-in that returns the dummy age key
#   - Tailscale: `tailscale` is a stand-in that records being called
#   - the machine that has the large assets: a directory of dummy files,
#     given to the command as DOTFILES_ASSET_SOURCE
# The secrets file in that copy is re-encrypted from the dummy secrets to
# the dummy key, with the repository's own ./secrets.sh capture.

FLOW_COMMAND_SHOWN="nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/install.sh'"
# README: 構成を変えたあとの再適用。
E2E_UPDATE_CMD="nixos-rebuild switch --flake ~/dotfiles/nixos --sudo"

flow_prepare() {
  local in="$WORK/secret-input" pub stubs="$SHARE/stubs"
  mkdir -p "$in/home" "$in/bin" "$stubs"
  cat > "$RESULTS/stand-ins.txt" <<'T'
'gh auth login && gh repo clone' -> ハーネスが用意した写しを VM の中の bare リポジトリに置き、そこからの git clone (push の先もそこ)
1 コマンドの実行中の gh -> 「サインイン済み」と答えるだけの代役 (README の gh auth login のあとの状態。そのログインは再起動で消える)。トークンは渡さない (ダミーを nix に渡すと GitHub からの取得が 401 になる)。再起動後の検査 (I1-I3) は本物の gh
GitHub の API (I2 の gh auth status だけ) -> ダミーのトークンにだけ 200 を返す代役
tailscale (1 コマンドの実行中) -> 呼ばれたことを記録する代役。本物の tailnet にはログインしない
大きなファイルの取得元 -> ダミーのファイルを置いたディレクトリ (DOTFILES_ASSET_SOURCE)。tailnet 上の機体からの取得ではない
1Password の `op` -> ダミーの age 鍵を返す代役
nixos/secrets/secrets.yaml -> ダミーの秘密をダミーの鍵で暗号化したもの (./secrets.sh capture で作成)
sudo -> パスワードなし (ハーネスは入力できない)
T

  # Dummy age key, and the dummy secrets encrypted to it by the repo's tool.
  age-keygen -o "$in/age.txt" 2> /dev/null
  pub="$(age-keygen -y "$in/age.txt")"
  cp -a "$SHARE/fixtures/secrets/." "$in/home/"
  printf '#!/bin/sh\ncat %q\n' "$SHARE/fixtures/gh-token" > "$in/bin/gh"
  chmod +x "$in/bin/gh"
  ( cd "$WORK/src" &&
    HOME="$in/home" XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}" PATH="$in/bin:$PATH" \
      SOPS_RECIPIENT="$pub" ./secrets.sh capture )
  sed -i "s/age1[a-z0-9]*/$pub/" "$WORK/src/.sops.yaml"
  git -C "$WORK/src" add -A
  git -C "$WORK/src" -c user.name=e2e -c user.email=e2e@invalid commit -q -m "dummy secrets for the test"
  # What the checks compare against is this commit.
  rm -rf "$SHARE/repo"; mkdir "$SHARE/repo"
  git -C "$WORK/src" archive HEAD | tar -x -C "$SHARE/repo"
  cp -a "$WORK/src" "$SHARE/src"

  # Stand-ins for the two sign-ins.
  cp "$in/age.txt" "$stubs/age-key.txt"
  cat > "$stubs/op" <<'S'
#!/bin/sh
# Stand-in for the 1Password CLI: signed in, and every item is the dummy key.
case "$1" in
  whoami) echo "e2e@invalid" ;;
  read) grep '^AGE-SECRET-KEY-' /run/e2e/stubs/age-key.txt | tr -d '\n' ;;
  item) [ "$2" = get ] && grep '^AGE-SECRET-KEY-' /run/e2e/stubs/age-key.txt ;;
  *) exit 0 ;;
esac
S
  cat > "$stubs/gh" <<'S'
#!/bin/sh
# Stand-in for gh while the one command runs: already signed in (the README
# runs `gh auth login` first). It keeps nothing on disk.
echo "$*" >> /run/e2e/results/gh-stub-calls.log
case "$1 $2" in
  "auth status") exit 0 ;;
  # No token is handed out: nix would send the dummy to GitHub and get 401.
  "auth token") exit 1 ;;
  "auth login") cat > /dev/null ;;
  *) exit 0 ;;
esac
S
  cat > "$stubs/tailscale" <<'S'
#!/bin/sh
# Stand-in for the tailscale CLI: logged out until `up`, then running with
# no peers. The state is in memory only.
echo "$*" >> /run/e2e/results/tailscale-stub-calls.log
state=/dev/shm/e2e-tailscale-up
case "$1" in
  up) : > "$state"; chmod 644 "$state"; echo "Success." ;;
  status)
    [ -e "$state" ] || { echo "Logged out."; exit 1; }
    case "$*" in
      *--json*) echo '{"BackendState":"Running","Self":{"HostName":"e2e","Online":true},"Peer":{}}' ;;
      *) echo "100.64.0.1  e2e  e2e@  linux  -" ;;
    esac ;;
  *) exit 0 ;;
esac
S
  chmod +x "$stubs/op" "$stubs/gh" "$stubs/tailscale"
}

flow_run() {
  # The origin is a bare repository inside the VM, so that the command can
  # push the new host to it as it would to GitHub.
  vm_command "$E2E_USER" \
    "nix-shell -p git gh --run 'git clone -q --bare /run/e2e/src ~/e2e-origin.git && git clone -q ~/e2e-origin.git ~/dotfiles && PATH=/run/e2e/stubs:\$PATH DOTFILES_ASSET_SOURCE=/run/e2e/fixtures/assets ~/dotfiles/install.sh'"
}
