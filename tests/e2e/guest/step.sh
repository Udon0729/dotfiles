#!/usr/bin/env bash
# Run one command as the user on a machine that has already been handed
# over (no sshd any more), then power off. Started by the unit the harness
# injects; used by the flow "upgrade" for `git pull && ./install.sh`.
S=/run/e2e
R=$S/results
export PATH=/run/current-system/sw/bin:/run/wrappers/bin:$PATH
. "$S/env"
exec >> "$R/step.log" 2>&1
echo "step: $(date -Is) $(readlink -f /run/current-system)"
for _ in $(seq 60); do curl -fsI --max-time 5 https://cache.nixos.org > /dev/null 2>&1 && break; sleep 2; done
runuser -u "$E2E_USER" -- env HOME="/home/$E2E_USER" USER="$E2E_USER" LOGNAME="$E2E_USER" \
  timeout "${E2E_STEP_TIMEOUT:-10800}" bash -lc "bash $S/guest/command.sh" < /dev/null > "$R/command.out" 2>&1
echo "$?" > "$R/command.exit"
sync
touch "$R/step.done"
systemctl poweroff
