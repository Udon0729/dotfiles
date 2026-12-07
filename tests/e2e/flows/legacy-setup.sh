# Flow "legacy-setup": the README of main as of 0c1a769.
#
#   nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/setup.sh <host>'
#
# run on the new machine as the user. The test cannot sign in to GitHub, so
# the clone comes from the harness's copy of the commit; everything else is
# the command as written.

# setup.sh takes the new name as an argument; the machine still has the
# installer's default one.
BASE_HOSTNAME=nixos

FLOW_COMMAND_SHOWN="nix-shell -p git gh --run 'gh auth login && gh repo clone Udon0729/dotfiles ~/dotfiles && ~/dotfiles/setup.sh $E2E_HOST'"
# README: setup.sh can be re-run; there is no other update command.
E2E_UPDATE_CMD="cd ~/dotfiles && ./setup.sh $E2E_HOST"

flow_prepare() {
  cp -a "$WORK/src" "$SHARE/src"
  interactive "README のコマンドに含まれる 'gh auth login' は対話式 (テストでは手元の写しからの clone に置き換えた)"
  # A person at the keyboard would see 'tailscale up' print a login URL and
  # wait. Note it and end the wait, so that the remaining steps still run.
  cat > "$SHARE/guest/watchdog.sh" <<'W'
#!/bin/sh
while [ ! -e /run/e2e/results/command.exit ]; do
  if p=$(pgrep -of 'tailscale up'); then
    sleep 90
    if kill -0 "$p" 2>/dev/null; then
      echo "setup.sh の 'sudo tailscale up' がブラウザでのログインを待って止まった (90 秒後にテストが中断)" >> /run/e2e/results/interactive.log
      kill "$p"
    fi
  fi
  sleep 5
done
W
}

flow_run() {
  local i
  vssh root "nohup setsid sh /run/e2e/guest/watchdog.sh > /dev/null 2>&1 &"
  vssh "$E2E_USER" "nohup setsid bash -lc '
      timeout $COMMAND_TIMEOUT nix-shell -p git gh --run \"git clone -q /run/e2e/src ~/dotfiles && ~/dotfiles/setup.sh $E2E_HOST\" \
        < /dev/null > /run/e2e/results/command.out 2>&1
      echo \$? > /run/e2e/results/command.exit' > /dev/null 2>&1 &"
  # sshd goes away when the machine switches to the new system, so wait on
  # the shared directory rather than on the connection.
  for i in $(seq $((COMMAND_TIMEOUT / 10 + 30))); do
    [ -e "$RESULTS/command.exit" ] && break
    vm_running || { echo "the VM stopped while the command was running"; return 99; }
    sleep 10
  done
  cat "$RESULTS/command.out" 2>/dev/null
  [ -e "$RESULTS/command.exit" ] || { echo "no result after $COMMAND_TIMEOUT s"; return 124; }
  return "$(cat "$RESULTS/command.exit")"
}
