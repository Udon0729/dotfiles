# Flow "upgrade": a machine that was handed over with an older main is
# brought up to the commit under test by pulling and running install.sh
# again (CRITERIA.md M1).
#
#   1. the one command, with the repository as it was at OLD_REV. Its
#      install.sh leaves the new host definition uncommitted.
#   2. the machine is restarted, and the origin moves on to the commit
#      under test
#   3. cd ~/dotfiles && git pull && ./install.sh (run by the machine itself:
#      after the first run it has no sshd for the harness to use)
#
# The stand-ins and the dummy secrets are those of the flow "install".
OLD_REV="${E2E_OLD_REV:-f99f22d}"
source "$HERE/flows/install.sh"
eval "install_$(declare -f flow_prepare)"

flow_prepare() {
  local up="$WORK/upgrade-src"
  install_flow_prepare
  echo "流れ upgrade: 1 回目は $OLD_REV の main、そのあと git pull && ./install.sh でテスト対象のコミットへ" >> "$RESULTS/stand-ins.txt"
  # One history: the old tree, then the tree under test, both with the same
  # dummy secrets (a pull does not change the secrets).
  rm -rf "$up"; mkdir -p "$up"
  git -C "$REPO" archive "$OLD_REV" | tar -x -C "$up"
  cp "$WORK/src/nixos/secrets/secrets.yaml" "$up/nixos/secrets/secrets.yaml"
  cp "$WORK/src/.sops.yaml" "$up/.sops.yaml"
  git -C "$up" init -q -b main
  git -C "$up" add -A
  git -C "$up" -c user.name=e2e -c user.email=e2e@invalid commit -q -m "main at $OLD_REV (dummy secrets)"
  OLD_SHA="$(git -C "$up" rev-parse HEAD)"
  git -C "$up" rm -rq .
  git -C "$WORK/src" archive HEAD | tar -x -C "$up"
  git -C "$up" add -A
  git -C "$up" -c user.name=e2e -c user.email=e2e@invalid commit -q -m "commit under test (dummy secrets)"
  NEW_SHA="$(git -C "$up" rev-parse HEAD)"
  rm -rf "$SHARE/src"; cp -a "$up" "$SHARE/src"
}

flow_run() {
  local rc=0 pull
  echo "=== 1: the one command at $OLD_REV"
  vm_command "$E2E_USER" \
    "nix-shell -p git gh --run 'git clone -q --bare /run/e2e/src ~/e2e-origin.git && git -C ~/e2e-origin.git update-ref refs/heads/main $OLD_SHA && git clone -q ~/e2e-origin.git ~/dotfiles && PATH=/run/e2e/stubs:\$PATH ~/dotfiles/install.sh'" || rc=$?
  cp "$RESULTS/command.out" "$RESULTS/command-first.out" 2> /dev/null || true
  rm -f "$RESULTS/command.exit" "$RESULTS/command.out"
  [ "$rc" = 0 ] || { printf 'M1\tFAIL\tthe first run, at %s, ended with exit code %s\n' "$OLD_REV" "$rc" > "$RESULTS/m1.tsv"; return "$rc"; }

  echo "=== 2: restart; origin moves to the commit under test; git pull && ./install.sh"
  # After the first run sudo asks for the password (the empty machine did
  # not): a stand-in types the dummy password into the real sudo.
  mkdir -p "$SHARE/stubs-sudo"
  cat > "$SHARE/stubs-sudo/sudo" <<'S'
#!/bin/sh
echo e2e-dummy-password | /run/wrappers/bin/sudo -S -p '' "$@"
S
  chmod +x "$SHARE/stubs-sudo/sudo"
  echo "2 回目の sudo -> ダミーのパスワードを本物の sudo に入力する代役 (1 回目の空の機体はパスワードなし)" >> "$RESULTS/stand-ins.txt"
  vm_boot_command \
    "~/.config/hypr/capsule/scripts/set-wallpaper --restore > /run/e2e/results/first-login.log 2>&1; cd ~/dotfiles && git status --short > /run/e2e/results/status-before-pull.txt && git -C ~/e2e-origin.git update-ref refs/heads/main $NEW_SHA && { git pull; echo \$? > /run/e2e/results/pull.exit; } && [ \"\$(cat /run/e2e/results/pull.exit)\" = 0 ] && PATH=/run/e2e/stubs-sudo:/run/e2e/stubs:\$PATH DOTFILES_ASSET_SOURCE=/run/e2e/fixtures/assets ./install.sh" || rc=$?
  pull="$(cat "$RESULTS/pull.exit" 2> /dev/null || echo none)"
  if [ "$pull" != 0 ]; then
    printf 'M1\tFAIL\tgit pull ended with exit code %s (uncommitted before the pull: %s)\n' "$pull" "$(tr '\n' ' ' < "$RESULTS/status-before-pull.txt" | cut -c1-200)" > "$RESULTS/m1.tsv"
  elif [ "$rc" != 0 ]; then
    printf 'M1\tFAIL\tgit pull succeeded, the second ./install.sh ended with exit code %s\n' "$rc" > "$RESULTS/m1.tsv"
  elif ! grep -q "nixos/hosts/$E2E_HOST" "$RESULTS/status-before-pull.txt"; then
    printf 'M1\tFAIL\tthe host definition was not uncommitted before the pull, so the case was not exercised\n' > "$RESULTS/m1.tsv"
  else
    printf 'M1\tPASS\tgit pull with the host definition uncommitted (%s), then ./install.sh: exit 0\n' "$(tr '\n' ' ' < "$RESULTS/status-before-pull.txt" | cut -c1-120)" > "$RESULTS/m1.tsv"
  fi
  return "$rc"
}
