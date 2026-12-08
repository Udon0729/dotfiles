#!/usr/bin/env bash
# Started inside the VM by the unit the harness injects on the check boot.
S=/run/e2e
R=$S/results
export PATH=/run/current-system/sw/bin:/run/wrappers/bin:$PATH
exec >>"$R/postboot.log" 2>&1
echo "postboot: $(date -Is) $(readlink -f /run/current-system)"
bash "$S/guest/check.sh"
echo "$?" > "$R/check.exit"
journalctl -b --no-pager -p warning > "$R/journal-warnings.log" 2>&1
sync
touch "$R/done"
systemctl poweroff
