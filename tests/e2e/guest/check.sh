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
  local f=/run/current-system/sw/share/wayland-sessions/hyprland.desktop dm dirs d conf
  [ -e "$f" ] || { echo "no $f"; return 1; }
  dm=$(systemctl is-active display-manager.service)
  [ "$dm" = active ] || { echo "display-manager.service is $dm"; return 1; }
  conf=$(cat /etc/sddm.conf /etc/sddm.conf.d/*.conf 2>/dev/null)
  # No one has to pick a session on the login screen.
  printf '%s\n' "$conf" | grep -Eq '^DefaultSession *= *hyprland\.desktop' ||
    { echo "SDDM's DefaultSession is not hyprland.desktop"; return 1; }
  # Where SDDM itself looks.
  dirs=$(printf '%s\n' "$conf" | sed -n 's/^SessionDir *= *//p' | tr ':\n' '  ')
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

# --- H: commands that used to be installed by hand ---------------------------
# Run as the user's login shell, with no desktop session.
ushell() { asuser timeout "${T:-900}" bash -lc "$1" < /dev/null; }
fetch() { curl -fsSL --retry 3 --connect-timeout 10 --max-time 60 "$1"; }
# The command name the hook must refuse, kept out of this file's own text.
BLOCKED=$(printf 'a%sy' g)

h1() {
  local out want
  out=$(T=900 ushell 'claude --version' 2> "$R/h1.err") || { echo "claude --version failed: $(tail -3 "$R/h1.err")"; return 1; }
  want=$(fetch https://downloads.claude.ai/claude-code-releases/latest) || { echo "could not read the published latest version"; return 1; }
  [ "$out" = "$want (Claude Code)" ] && { echo "$out (the published latest)"; return 0; }
  echo "claude --version printed '$out', the published latest is $want"
  return 1
}
h2() {
  local out want
  out=$(T=900 ushell 'opencode --version' 2> "$R/h2.err") || { echo "opencode --version failed: $(tail -3 "$R/h2.err")"; return 1; }
  want=$(fetch 'https://registry.npmjs.org/@opencode%2fcli-linux-x64/latest' |
    python3 -c 'import json,sys; print(json.load(sys.stdin)["version"])') || { echo "could not read the published latest version"; return 1; }
  case "$out" in "$want" | "v$want" | "opencode v$want" | "opencode $want") echo "$out (the published latest)"; return 0 ;; esac
  echo "opencode --version printed '$out', the published latest is $want"
  return 1
}
h3() {
  local out script
  out=$(ushell 'codex --version' 2>&1) || { echo "codex --version failed: $out"; return 1; }
  ushell 'codex-update --help' > /dev/null 2>&1 || { echo "codex-update --help failed"; return 1; }
  script=$(ushell 'readlink -f "$(command -v codex-update)"')
  if grep -nE '/etc/nixos|#nixos|munaoka' "$script"; then echo "codex-update names a fixed place or host"; return 1; fi
  echo "$out; codex-update present and names no fixed place"
}
h4() {
  local w c
  w=$(T=1200 ushell 'wrangler --version' 2> "$R/h4-wrangler.err") || { echo "wrangler --version failed: $(tail -3 "$R/h4-wrangler.err")"; return 1; }
  c=$(T=1200 ushell 'cf --version' 2> "$R/h4-cf.err") || { echo "cf --version failed: $(tail -3 "$R/h4-cf.err")"; return 1; }
  echo "wrangler: $(echo "$w" | tail -1); cf: $(echo "$c" | tail -1)"
}
h5() {
  local rc=0 out f cmd n code
  out=$(ushell "block-antigravity-hook --check $BLOCKED; block-antigravity-hook --check ls" 2>&1 | tr '\n' ' ')
  [ "$out" = "BLOCK ok " ] || { rc=1; echo "block-antigravity-hook --check printed '$out';"; }
  for f in .claude/settings.json .codex/hooks.json; do
    asuser test -r "$H/$f" || { rc=1; echo "no ~/$f;"; continue; }
    n=0
    while IFS= read -r cmd; do
      n=$((n + 1))
      # Run it the way the agent does: through sh, the tool call on stdin.
      code=0
      printf '{"tool_name":"Bash","tool_input":{"command":"%s ."}}' "$BLOCKED" |
        asuser sh -c "$cmd" > /dev/null 2>&1 || code=$?
      [ "$code" = 2 ] || { rc=1; echo "~/$f: the hook '$cmd' does not refuse the command for $U (exit $code);"; }
      echo '{"tool_name":"Bash","tool_input":{"command":"ls"}}' | asuser sh -c "$cmd" > /dev/null 2>&1 ||
        { rc=1; echo "~/$f: the hook '$cmd' refuses ls;"; }
    done < <(python3 "$S/guest/hook-commands.py" "$H/$f")
    [ "$n" -gt 0 ] || { rc=1; echo "~/$f names no block-antigravity-hook;"; }
  done
  asuser grep -qE "pattern=\[\"$BLOCKED\"\].*forbidden" "$H/.codex/rules/default.rules" 2> /dev/null ||
    { rc=1; echo "~/.codex/rules/default.rules does not forbid it;"; }
  asuser grep -qE "\"$BLOCKED\*\"[[:space:]]*:[[:space:]]*\"deny\"" "$H/.config/opencode/opencode.jsonc" 2> /dev/null ||
    { rc=1; echo "~/.config/opencode/opencode.jsonc does not deny it;"; }
  [ "$rc" = 0 ] && echo "the hook works, and Claude Code, Codex and OpenCode all refuse the command"
  return $rc
}
h6() {
  ushell 'wayluse --help' > /dev/null 2>&1 || { echo "wayluse --help failed"; return 1; }
  [ -e /etc/systemd/user/wayluse.service ] || { echo "no user unit wayluse.service"; return 1; }
  [ -e /etc/systemd/user/graphical-session.target.wants/wayluse.service ] ||
    { echo "wayluse.service is not started by graphical-session.target"; return 1; }
  echo "wayluse runs; wayluse.service is wanted by graphical-session.target"
}
h7() {
  local rc=0 d bin interp links
  for d in claude-code-launcher opencode-launcher; do
    bin=$(readlink -f "$H/.local/share/$d/current" 2> /dev/null)
    [ -n "$bin" ] && [ -f "$bin" ] || { rc=1; echo "$d: nothing installed;"; continue; }
    links=$(find "$H/.local/share/$d" -maxdepth 1 -type l -lname '/nix/store/*' | tr '\n' ' ')
    [ -z "$links" ] || { rc=1; echo "$d: links into /nix/store: $links;"; }
    interp=$(python3 "$S/guest/elf-interp.py" "$bin" 2>&1) || interp=""
    [ -n "$interp" ] || { rc=1; echo "$d: no ELF interpreter found;"; continue; }
    case "$interp" in /nix/store/*) rc=1; echo "$d: interpreter is $interp;" ;; *) echo "$d: interpreter $interp;" ;; esac
    [ -e "$interp" ] || { rc=1; echo "$d: $interp does not exist;"; }
  done
  return $rc
}
h8() {
  local rc=0 c n=0 missing=""
  ushell 'compgen -c' 2> /dev/null | sort -u > "$R/commands.txt"
  while IFS= read -r c; do
    case "$c" in "" | "#"*) continue ;; esac
    n=$((n + 1))
    ushell "command -v $c" > /dev/null 2>&1 || { rc=1; missing="$missing $c"; }
  done < "$S/guest/expected-commands.txt"
  [ "$rc" = 0 ] && echo "all $n commands found ($(wc -l < "$R/commands.txt") commands in PATH)" || echo "not found:$missing"
  return $rc
}

# --- I: gh stays signed in ---------------------------------------------------
# The gh the configuration installed, never the install-time stand-in.
i1() {
  local want got cred gh
  want=$(cat "$S/fixtures/gh-token")
  gh=$(ushell 'command -v gh')
  case "$gh" in /run/e2e/*) echo "gh resolves to the stand-in $gh"; return 1 ;; esac
  got=$(ushell 'gh auth token' 2>&1) || { echo "gh auth token failed ($gh): $(echo "$got" | head -2)"; return 1; }
  [ "$got" = "$want" ] || { echo "gh auth token printed something else than the dummy token"; return 1; }
  cred=$(printf 'protocol=https\nhost=github.com\n\n' |
    asuser env GIT_TERMINAL_PROMPT=0 timeout 60 bash -lc 'git credential fill' 2>&1 | sed -n 's/^password=//p')
  [ "$cred" = "$want" ] || { echo "gh has the token, but git credential fill for github.com does not return it"; return 1; }
  echo "gh auth token and git credential fill both return the dummy token ($gh)"
}
i2() {
  local out rc=0 pid
  python3 "$S/guest/fake-github.py" "$S/fixtures/gh-token" "$S/fixtures/tls/cert.pem" "$S/fixtures/tls/key.pem" \
    18443 "$R/fake-github.log" &
  pid=$!
  sleep 2
  out=$(asuser env HTTPS_PROXY=http://127.0.0.1:18443 SSL_CERT_FILE="$S/fixtures/tls/cert.pem" \
    timeout 60 bash -lc 'gh auth status' 2>&1) || rc=$?
  kill "$pid" 2> /dev/null
  printf '%s\n' "$out" > "$R/gh-auth-status.log"
  [ "$rc" = 0 ] && { echo "gh auth status: exit 0 against the stand-in API ($(echo "$out" | grep -m1 -i 'logged in' | sed 's/^[^A-Za-z]*//'))"; return 0; }
  echo "gh auth status: exit $rc: $(echo "$out" | head -3)"
  return 1
}
i3() {
  local hits
  hits=$( { LC_ALL=C grep -rIlF -f "$S/fixtures/gh-token" "$H" 2> /dev/null
            LC_ALL=C grep -rIlF -f "$S/fixtures/gh-token" /nix/store 2> /dev/null; } | head -5)
  [ -z "$hits" ] && { echo "the dummy token is in no file under the home or /nix/store"; return 0; }
  echo "plaintext token in: $hits"
  return 1
}

# --- J: Tailscale and the large assets ---------------------------------------
j1() {
  grep -qE '^up( |$)' "$R/tailscale-stub-calls.log" 2> /dev/null &&
    { echo "the one command ran 'tailscale up' (stand-in)"; return 0; }
  echo "the one command did not run 'tailscale up'"
  return 1
}
j2() {
  local rc=0 d out
  while IFS= read -r d; do
    asuser test -d "$H/$d" || { rc=1; echo "missing: ~/$d;"; }
  done < "$S/fixtures/asset-dirs"
  out=$(same_tree "$S/fixtures/assets" "$H") || rc=1
  echo "$out"
  return $rc
}

# --- K: the units the Meridian session starts --------------------------------
k1() {
  local rc=0 n=0 u f exe units
  unit_file() { for d in "$H/.config/systemd/user" /etc/systemd/user; do [ -e "$d/$1" ] && { echo "$d/$1"; return 0; }; done; return 1; }
  f=$(unit_file hyprland-meridian.target) || { echo "no hyprland-meridian.target"; return 1; }
  units=$( { sed -n 's/^Wants=//p' "$f" | tr ' ' '\n'
             grep -rhoE 'hyprland-meridian-[a-z0-9-]+\.service' "$S/repo/config/hypr/meridian/scripts"; } | sort -u)
  for u in hyprland-meridian.target $units; do
    n=$((n + 1))
    f=$(unit_file "$u") || { rc=1; echo "missing: $u;"; continue; }
    grep -q munaoka "$f" && { rc=1; echo "$u names munaoka;"; }
    case "$u" in *.service) ;; *) continue ;; esac
    exe=$(sed -n 's/^ExecStart=[-@+!]*//p' "$f" | head -1 | cut -d' ' -f1 | sed "s|%h|$H|g")
    asuser test -x "$exe" || { rc=1; echo "$u: ExecStart '$exe' is not executable;"; }
  done
  [ "$rc" = 0 ] && echo "$n units present, every ExecStart executable"
  return $rc
}

# --- L: nothing is left to do by hand ----------------------------------------
# Runs before any H check starts one of these commands.
l1() {
  local rc=0 f
  for f in .local/share/claude-code-launcher/current .local/share/opencode-launcher/current \
    .local/share/npm-global/bin/wrangler .local/share/npm-global/bin/cf; do
    asuser test -x "$H/$f" || { rc=1; echo "not installed by the one command: ~/$f;"; }
  done
  [ "$rc" = 0 ] && echo "claude, opencode, wrangler and cf were installed by the one command"
  return $rc
}
l2() {
  local dirty mine ref found=""
  dirty=$(ushell "git -C '$E2E_REPO_IN_VM' status --porcelain -- nixos/hosts/$E2E_HOST" 2>&1)
  [ -z "$dirty" ] || { echo "uncommitted under nixos/hosts/$E2E_HOST: $(echo "$dirty" | tr '\n' ' ')"; return 1; }
  mine=$(ushell "git -C '$E2E_REPO_IN_VM' rev-parse HEAD:nixos/hosts/$E2E_HOST" 2> /dev/null) ||
    { echo "nixos/hosts/$E2E_HOST is not in the working copy's HEAD"; return 1; }
  for ref in $(ushell "git -C '$H/e2e-origin.git' for-each-ref --format='%(refname)' refs/heads"); do
    [ "$(ushell "git -C '$H/e2e-origin.git' rev-parse '$ref:nixos/hosts/$E2E_HOST'" 2> /dev/null)" = "$mine" ] && found=$ref
  done
  [ -n "$found" ] && { echo "committed, and pushed to the origin as $found"; return 0; }
  echo "nixos/hosts/$E2E_HOST is committed but in no branch of the origin"
  return 1
}
l4() {
  local link="$H/.local/state/hyprland-capsule/current-wallpaper" want how="made when the session started" target
  want=$(sed "s|@HOME@|$H|" "$S/repo/state/hyprland-capsule/wallpaper")
  if [ ! -L "$link" ]; then
    how="made by set-wallpaper --restore, run by this check"
    ushell "'$H/.config/hypr/capsule/scripts/set-wallpaper' --restore" > "$R/l4.log" 2>&1 ||
      { echo "set-wallpaper --restore failed: $(tail -2 "$R/l4.log")"; return 1; }
  fi
  target=$(readlink "$link" 2> /dev/null) || { echo "no ~/.local/state/hyprland-capsule/current-wallpaper"; return 1; }
  asuser test -f "$target" || { echo "current-wallpaper points to $target, which does not exist"; return 1; }
  [ "$target" = "$want" ] || { echo "current-wallpaper points to $target, the initial state says $want"; return 1; }
  echo "current-wallpaper -> ${target#"$H"/} ($how)"
}

for id in b1 b2 b3 b4 b5 b6 b7 c1 c2 c3 c4 c5 c6 d1 d2 d3 d4 d5 e1 f4 g1 l1 \
  h1 h2 h3 h4 h5 h6 h7 h8 i1 i2 i3 j1 j2 k1 l2 l4; do
  check "${id^^}" "$id"
done
! grep -q $'\tFAIL\t' "$OUT"
