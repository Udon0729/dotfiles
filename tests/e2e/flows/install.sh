# Flow "install": the one command at the top of the README, run on the new
# machine by its user.
#
#   nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/install.sh'
#
# Two things in it cannot be the real ones in a test, and are replaced:
#   - GitHub: the clone comes from the harness's copy of the commit, and
#     `gh` is a stand-in that accepts the (dummy) token
#   - 1Password: `op` is a stand-in that returns the dummy age key
# The secrets file in that copy is re-encrypted from the dummy secrets to
# the dummy key, with the repository's own ./secrets.sh capture.

FLOW_COMMAND_SHOWN="nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/install.sh'"
# README: 構成を変えたあとの再適用。
E2E_UPDATE_CMD="nixos-rebuild switch --flake ~/dotfiles/nixos --sudo"

flow_prepare() {
  local in="$WORK/secret-input" pub stubs="$SHARE/stubs"
  mkdir -p "$in/home" "$in/bin" "$stubs"
  cat > "$RESULTS/stand-ins.txt" <<'T'
'gh auth login && gh repo clone' -> ハーネスが用意した写しからの git clone。gh はダミーのトークンを受け取るだけの代役
1Password の `op` -> ダミーの age 鍵を返す代役
nixos/secrets/secrets.yaml -> ダミーの秘密をダミーの鍵で暗号化したもの (./secrets.sh capture で作成)
sudo -> パスワードなし (ハーネスは入力できない)
T

  # Dummy age key, and the dummy secrets encrypted to it by the repo's tool.
  age-keygen -o "$in/age.txt" 2> /dev/null
  pub="$(age-keygen -y "$in/age.txt")"
  cp -a "$SHARE/fixtures/secrets/." "$in/home/"
  printf '#!/bin/sh\necho gho_%s\n' "e2edummytoken0000000000000000000000000" > "$in/bin/gh"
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
# Stand-in for gh: not signed in until given a token on stdin.
case "$1 $2" in
  "auth token" | "auth status") [ -e "$HOME/.e2e-gh-token" ] && cat "$HOME/.e2e-gh-token" || exit 1 ;;
  "auth login") cat > "$HOME/.e2e-gh-token" ;;
  *) exit 0 ;;
esac
S
  chmod +x "$stubs/op" "$stubs/gh"
}

flow_run() {
  vm_command "$E2E_USER" \
    "nix-shell -p git gh --run 'git clone -q /run/e2e/src ~/dotfiles && PATH=/run/e2e/stubs:\$PATH ~/dotfiles/install.sh'"
}
