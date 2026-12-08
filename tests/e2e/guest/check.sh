#!/usr/bin/env bash
# The checks of CRITERIA.md, run as root inside the rebooted VM.
# Writes one line per criterion to results/checks.tsv: ID, PASS|FAIL, detail.
set -u
S=${E2E_SHARE:-/run/e2e}
R=$S/results
export PATH=/run/current-system/sw/bin:/run/wrappers/bin:$PATH
# E2E_HOST, E2E_USER, E2E_REPO_IN_VM, E2E_UPDATE_CMD
. "$S/env"
U=$E2E_USER
H=/home/$U
OUT=$R/checks.tsv
: > "$OUT"

asuser() { runuser -u "$U" -- env HOME="$H" USER="$U" LOGNAME="$U" "$@"; }

# check <ID> <function> [args]: PASS when the function returns 0. What it
# prints becomes the detail.
check() {
  local id=$1 detail rc=0
  shift
  detail="$("$@" 2>&1)" || rc=$?
  detail="$(printf '%s' "$detail" | tr '\n\t' '  ' | cut -c1-600)"
  if [ "$rc" = 0 ]; then printf '%s\tPASS\t%s\n' "$id" "$detail" >> "$OUT"
  else printf '%s\tFAIL\t%s\n' "$id" "$detail" >> "$OUT"; fi
  echo "$id rc=$rc $detail"
}

# Every file under <src> exists at the same relative path under <dst> with
# the same content, as seen by the user.
same_tree() {
  local src=$1 dst=$2 mode=${3:-content} n=0 bad=0 first="" f rel want
  [ -d "$src" ] || { echo "the commit tracks nothing under ${src#"$S"/repo/}"; return 0; }
  while IFS= read -r -d '' f; do
    rel=${f#"$src"/}
    n=$((n + 1))
    if [ "$mode" = exists ]; then
      asuser test -r "$dst/$rel" && continue
    elif [ -L "$f" ]; then
      want=$(readlink "$f")
      case "$want" in /*) ;; *) want="$(dirname "$dst/$rel")/$want" ;; esac
      if { [ -e "$dst/$rel" ] || [ -L "$dst/$rel" ]; } &&
        [ "$(realpath -m -- "$dst/$rel")" = "$(realpath -m -- "$want")" ]; then continue; fi
    else
      asuser cmp -s -- "$f" "$dst/$rel" && continue
    fi
    bad=$((bad + 1))
    [ "$bad" -le 5 ] && first="$first $rel;"
  done < <(find "$src" \( -type f -o -type l \) -print0)
  if [ "$bad" = 0 ]; then echo "$n files"; return 0; fi
  echo "$bad of $n files missing or different under $dst:$first"
  return 1
}

b1() {
  local i
  for i in $(seq 120); do
    systemctl is-active -q graphical.target && { echo "graphical.target active"; return 0; }
    sleep 5
  done
  echo "graphical.target not reached in 10 min: $(systemctl is-active graphical.target)"
  return 1
}

expected_toplevel() {
  if [ -s "$S/expected-toplevel" ]; then
    cat "$S/expected-toplevel"
  else
    asuser nix --extra-experimental-features 'nix-command flakes' eval --raw \
      "$E2E_REPO_IN_VM/nixos#nixosConfigurations.$E2E_HOST.config.system.build.toplevel.outPath" \
      2>> "$R/b2-eval.log"
  fi
}
b2() {
  local cur want
  cur=$(readlink -f /run/current-system)
  want=$(expected_toplevel) || { echo "could not evaluate nixosConfigurations.$E2E_HOST from $E2E_REPO_IN_VM (running: $cur): $(tail -3 "$R/b2-eval.log" 2>/dev/null)"; return 1; }
  [ "$cur" = "$want" ] && { echo "$cur"; return 0; }
  echo "running $cur, expected $want"
  return 1
}

b3() { local h; h=$(hostname); [ "$h" = "$E2E_HOST" ] && echo "$h" || { echo "hostname is $h, expected $E2E_HOST"; return 1; }; }

b4() {
  local i failed
  for i in $(seq 60); do
    [ "$(systemctl is-system-running 2>/dev/null)" = starting ] || break
    sleep 5
  done
  failed=$(systemctl --failed --no-legend --plain | awk '{print $1}' | tr '\n' ' ')
  [ -z "$failed" ] && { echo "none failed ($(systemctl is-system-running))"; return 0; }
  systemctl --failed --no-pager > "$R/failed-units.log" 2>&1
  for u in $failed; do journalctl -b --no-pager -u "$u" | tail -30; done >> "$R/failed-units.log" 2>&1
  echo "failed: $failed"
  return 1
}

b5() {
  local f=/run/current-system/sw/share/wayland-sessions/hyprland.desktop dm dirs d
  [ -e "$f" ] || { echo "no $f"; return 1; }
  dm=$(systemctl is-active display-manager.service)
  [ "$dm" = active ] || { echo "display-manager.service is $dm"; return 1; }
  # Where SDDM itself looks.
  dirs=$(cat /etc/sddm.conf /etc/sddm.conf.d/*.conf 2>/dev/null | sed -n 's/^SessionDir *= *//p' | tr ':\n' '  ')
  [ -n "$dirs" ] || { echo "no SessionDir in /etc/sddm.conf or /etc/sddm.conf.d"; return 1; }
  for d in $dirs; do
    [ -e "$d/hyprland.desktop" ] && { echo "hyprland.desktop in the system path and in SDDM's $d; display-manager active"; return 0; }
  done
  echo "hyprland.desktop is not in SDDM's session directories: $dirs"
  return 1
}

b6() {
  local p
  p=$(asuser bash -lc 'command -v quickshell' 2>/dev/null) && [ -n "$p" ] && { echo "$p"; return 0; }
  echo "quickshell is not in $U's PATH"
  return 1
}

b7() {
  local hash
  id "$U" > /dev/null 2>&1 || { echo "no user $U"; return 1; }
  id -nG "$U" | tr ' ' '\n' | grep -qx wheel || { echo "$U is not in wheel"; return 1; }
  hash=$(getent shadow "$U" | cut -d: -f2)
  case "$hash" in
    "" | "!"* | "*"*) echo "$U has no usable password (shadow field: '${hash:0:1}')"; return 1 ;;
  esac
  echo "$U exists, in wheel, password set"
}

c1() { same_tree "$S/repo/config/hypr" "$H/.config/hypr"; }
c2() { asuser test -r "$H/.config/hypr/monitors.lua" && echo present || { echo "no ~/.config/hypr/monitors.lua"; return 1; }; }
c3() {
  local d rc=0 out total=0
  for d in "$S"/repo/config/*/; do
    d=${d%/}
    [ "$(basename "$d")" = hypr ] && continue
    out=$(same_tree "$d" "$H/.config/$(basename "$d")") || { rc=1; echo "$(basename "$d"): $out"; }
    total=$((total + 1))
  done
  [ "$rc" = 0 ] && echo "$total directories"
  return $rc
}
c4() {
  local rc=0 out
  out=$(same_tree "$S/repo/share/quickshell/ukishima" "$H/.local/share/quickshell/ukishima") || rc=1
  echo "ukishima: $out"
  out=$(same_tree "$S/repo/state" "$H/.local/state" exists) || rc=1
  echo "state: $out"
  return $rc
}
c5() {
  local rc=0 out f
  out=$(same_tree "$S/repo/home" "$H") || rc=1
  echo "$out"
  if [ -d "$S/repo/home/.local/bin" ]; then
    for f in "$S"/repo/home/.local/bin/*; do
      asuser test -x "$H/.local/bin/$(basename "$f")" || { rc=1; echo "not executable: .local/bin/$(basename "$f")"; }
    done
  fi
  return $rc
}
c6() {
  asuser test -w "$H/.config/hypr/hyprland.lua" && echo "hyprland.lua is writable by $U" ||
    { echo "~/.config/hypr/hyprland.lua is missing or not writable by $U ($(readlink -f "$H/.config/hypr/hyprland.lua" 2>&1))"; return 1; }
}

SECRETS=(.ssh/id_ed25519 .ssh/id_ed25519.pub .ssh/config .ssh/known_hosts
  .config/hypr/scripts/quickshell/calendar/.env)
STRICT=(.ssh/id_ed25519 .config/hypr/scripts/quickshell/calendar/.env)

d1() {
  local rc=0 f
  for f in "${SECRETS[@]}"; do
    if ! asuser test -r "$H/$f"; then rc=1; echo "missing: ~/$f;"
    elif ! asuser cat "$H/$f" | cmp -s - "$S/fixtures/secrets/$f"; then rc=1; echo "differs from the dummy: ~/$f;"; fi
  done
  [ "$rc" = 0 ] && echo "5 files match the dummies"
  return $rc
}
d2() {
  local rc=0 f st owner mode
  for f in "${SECRETS[@]}"; do
    st=$(stat -L -c '%U %a' "$H/$f" 2>/dev/null) || { rc=1; echo "missing: ~/$f;"; continue; }
    owner=${st% *}; mode=${st#* }
    [ "$owner" = "$U" ] || { rc=1; echo "~/$f owned by $owner;"; }
    if [[ " ${STRICT[*]} " == *" $f "* ]]; then
      [ "$mode" = 600 ] || { rc=1; echo "~/$f mode $mode, want 600;"; }
    else
      [ $((0$mode & 022)) = 0 ] || { rc=1; echo "~/$f mode $mode is group/other writable;"; }
    fi
  done
  st=$(stat -L -c '%U %a' "$H/.ssh" 2>/dev/null) || st="missing"
  [ "$st" = "$U 700" ] || { rc=1; echo "~/.ssh is '$st', want '$U 700';"; }
  [ "$rc" = 0 ] && echo "owners and modes as required"
  return $rc
}
d3() {
  local got want
  got=$(asuser ssh-keygen -y -f "$H/.ssh/id_ed25519" 2>&1) || { echo "ssh-keygen: $got"; return 1; }
  want=$(asuser cut -d' ' -f1,2 "$H/.ssh/id_ed25519.pub" 2>&1)
  [ "$(echo "$got" | cut -d' ' -f1,2)" = "$want" ] && echo "private key usable, matches .pub" ||
    { echo "public key derived from the private key does not match id_ed25519.pub"; return 1; }
}
d4() {
  local hits
  hits=$(LC_ALL=C grep -rIlF -f "$S/fixtures/markers" /nix/store 2>/dev/null | head -5)
  [ -z "$hits" ] && { echo "no dummy secret plaintext in /nix/store"; return 0; }
  echo "plaintext in store: $hits"
  return 1
}
d5() {
  local rc=0 f st found=0
  for f in ${E2E_KEY_FILES:-/var/lib/sops-nix/key.txt}; do
    [ -e "$f" ] || continue
    found=1
    st=$(stat -L -c '%U %a' "$f")
    [ "${st% *}" = root ] && [ $((0${st#* } & 077)) = 0 ] || { rc=1; echo "$f is '$st';"; }
  done
  [ "$rc" = 0 ] && { [ "$found" = 1 ] && echo "key file is root-only" || echo "no decryption key on disk"; }
  return $rc
}

e1() {
  local rc=0 out
  [ -n "${E2E_UPDATE_CMD:-}" ] || { echo "README names no update command"; return 1; }
  if ! asuser timeout 3600 bash -lc "$E2E_UPDATE_CMD" < /dev/null > "$R/update.log" 2>&1; then
    echo "update command failed: $E2E_UPDATE_CMD: $(tail -3 "$R/update.log")"
    return 1
  fi
  out=$(b2) || { rc=1; echo "after update, B2: $out;"; }
  out=$(c1) || { rc=1; echo "after update, C1: $out;"; }
  out=$(d1) || { rc=1; echo "after update, D1: $out;"; }
  [ "$rc" = 0 ] && echo "update command succeeded; B2, C1, D1 still hold"
  return $rc
}

f4() {
  local hits
  hits=$( { find "$H/.config" "$H/.local" "$H/.ssh" /etc -xdev -type l -lname '*munaoka*' 2>/dev/null
            grep -rIl --exclude-dir=.git munaoka "$H/.config" "$H/.local" /etc 2>/dev/null; } | head -8)
  [ -z "$hits" ] && { echo "nothing in the home or /etc names munaoka"; return 0; }
  echo "names munaoka: $hits"
  return 1
}

g1() {
  local rc=0 f
  [ -e "$S/preseed" ] || { echo "not exercised in this run (no files were placed beforehand)"; return 0; }
  for f in .config/hypr.pre-hm/old-file .bashrc.pre-hm .ssh/config.pre-sops; do
    [ "$(asuser cat "$H/$f" 2>/dev/null)" = "e2e earlier content" ] ||
      { rc=1; echo "not kept: ~/$f;"; }
  done
  [ "$rc" = 0 ] && echo "the three earlier files are kept aside, unchanged"
  return $rc
}

for id in b1 b2 b3 b4 b5 b6 b7 c1 c2 c3 c4 c5 c6 d1 d2 d3 d4 d5 e1 f4 g1; do
  check "${id^^}" "$id"
done
! grep -q $'\tFAIL\t' "$OUT"
