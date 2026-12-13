#!/usr/bin/env bash
# install.sh — hand this configuration over to the machine it is run on.
#
# Usage:
#   ./install.sh                 # this machine, under its current host name
#   ./install.sh <hostname>      # give the machine this host name instead
#   ./install.sh --build-only    # define the host and build it, change nothing else
#
# The machine is taken as it is: the host name it has, the user running
# this, and the place this repository was cloned to. Nothing has to be
# written into the repository beforehand.
#
#   1. nixos/hosts/<hostname>/ is created from the template with those
#      three values and this machine's hardware configuration
#   2. the key that decrypts nixos/secrets/ is fetched from 1Password (the
#      only sign-in) and installed for root; if 1Password also has a
#      Tailscale auth key, it is read in the same session
#   3. nixos-rebuild switch: the system, the links from the home directory
#      into this repository (Home Manager), and the secrets (sops-nix)
#   4. claude, opencode, wrangler and cf are fetched from their distributors
#   5. the machine joins the tailnet: with the auth key from 1Password when
#      there is one, otherwise with one sign-in in a browser
#   6. the wallpapers and lock screen themes, too large for git, are copied
#      from a machine on the tailnet that has them (fetch-assets.sh)
#   7. the new host definition is committed and pushed (gh uses the
#      github_token secret, so no GitHub sign-in is needed)
#
# A machine that was handed over earlier is brought up to date the same way:
#   git pull && ./install.sh
#
# The source of step 6 can be named for one run:
#   DOTFILES_ASSET_SOURCE=<host or directory> ./install.sh
#
# Re-running is safe: a host that is already defined is only rebuilt.
set -euo pipefail
cd "$(dirname "$0")"
REPO="$(pwd -P)"
source ./targets.sh

NAME=""
BUILD_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --build-only) BUILD_ONLY=1 ;;
    -*) echo "unknown option: $arg" >&2; exit 1 ;;
    *) NAME="$arg" ;;
  esac
done

say() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die() { echo "install: $*" >&2; exit 1; }

[ -e /etc/NIXOS ] || die "this is not NixOS"
[ "$(id -u)" != 0 ] || die "run as your user, not root (sudo is used where needed)"
[ -d /sys/firmware/efi ] || die "the shared configuration boots with systemd-boot and needs UEFI"
command -v git >/dev/null || die "git is needed: run inside 'nix-shell -p git'"

ME="$(id -un)"
[ -n "$NAME" ] || NAME="$(hostname)"
[[ "$NAME" =~ ^[a-z][a-z0-9-]*$ ]] || die "host name '$NAME' must be lowercase letters, digits and '-':
       pass another one: $0 <hostname>"
[ "$NAME" != _template ] || die "pick a real host name"

export NIX_CONFIG="experimental-features = nix-command flakes"
if command -v gh >/dev/null && token="$(gh auth token 2>/dev/null)"; then
  NIX_CONFIG+=$'\n'"access-tokens = github.com=$token"
fi

HOST="nixos/hosts/$NAME"
root_uuid="$(findmnt -no UUID /)"

# --- 1. host definition ------------------------------------------------------
if [ -d "$HOST" ]; then
  say "host '$NAME' is already defined"
  grep -q "$root_uuid" "$HOST/hardware-configuration.nix" || die \
    "$HOST describes a different machine (its disks are not this one's).
       Give this PC another name: $0 <hostname>"
  grep -q "my.user.name = \"$ME\";" "$HOST/default.nix" || die \
    "$HOST is set up for another user (see my.user.name in $HOST/default.nix), you are '$ME'"
  grep -q "my.dotfiles.path = \"$REPO\";" "$HOST/default.nix" || die \
    "$HOST expects this repository somewhere else (see my.dotfiles.path in $HOST/default.nix), it is at $REPO"
else
  say "defining host '$NAME' for user '$ME' from the template"
  mkdir "$HOST"
  sudo nixos-generate-config --show-hardware-config > "$HOST/hardware-configuration.nix"

  # stateVersion records the release this machine was installed with.
  state="$(sed -n 's/^[[:space:]]*system\.stateVersion[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' \
    /etc/nixos/configuration.nix 2>/dev/null | head -1 || true)"
  [ -n "$state" ] || state="$(nixos-version | cut -d. -f1,2)"

  text="$(cat nixos/hosts/_template/default.nix)"
  text="${text//@HOSTNAME@/$NAME}"
  text="${text//@USER@/$ME}"
  text="${text//@DOTFILES@/$REPO}"
  text="${text//@STATE_VERSION@/$state}"
  printf '%s\n' "$text" > "$HOST/default.nix"
  echo "created $HOST (user $ME, stateVersion $state)"
fi
git add -A "$HOST" # flakes only see files git knows about

if [ "$BUILD_ONLY" = 1 ]; then
  say "building the system"
  nixos-rebuild build --flake "$REPO/nixos#$NAME"
  say "build only: nothing was activated"
  exit 0
fi

# --- 2. secrets key ----------------------------------------------------------
# The system decrypts nixos/secrets/ when it is activated, so the key has to
# be in place before the switch. One 1Password session is kept for both the
# age key and the optional Tailscale auth key; it is removed before the long
# build.
say "key for the encrypted secrets (1Password)"
OP_WORK=""
if [ -z "${OP_CONFIG_DIR:-}" ]; then
  base="${XDG_RUNTIME_DIR:-/dev/shm}"
  [ -d "$base" ] && [ -w "$base" ] || base="${TMPDIR:-/tmp}"
  OP_WORK="$(umask 077; mktemp -d "$base/dotfiles-op.XXXXXX")"
  export OP_CONFIG_DIR="$OP_WORK/op"
  mkdir -p "$OP_CONFIG_DIR"; chmod 700 "$OP_CONFIG_DIR"
fi
op_cleanup() { [ -z "${OP_WORK:-}" ] || rm -rf "$OP_WORK"; }
trap op_cleanup EXIT

./secrets.sh unlock || die "the secrets key is not installed.
       Re-run $0, or install the key by hand: ./secrets.sh unlock <key-file>"

# Optional: join the tailnet without opening a browser. The item is not
# required; without it step 5 falls back to `tailscale up` in the browser.
TAILSCALE_AUTHKEY=""
TAILSCALE_AUTHKEY="$(./secrets.sh opfield "$OP_TAILSCALE_ITEM" "$OP_TAILSCALE_FIELD" 2>/dev/null || true)"
[ -z "$TAILSCALE_AUTHKEY" ] || echo "read the Tailscale auth key from 1Password"

if [ -n "$OP_WORK" ]; then
  rm -rf "$OP_WORK"
  OP_WORK=""
  unset OP_CONFIG_DIR
fi
trap - EXIT

# --- 3. system, home links, secrets -----------------------------------------
say "building and switching to the system (this can take a while the first time)"
nixos-rebuild switch --flake "$REPO/nixos#$NAME" --sudo
# The new system's commands (tailscale, rsync), wherever this was started from.
export PATH="$PATH:/run/current-system/sw/bin:/run/wrappers/bin"

# Home Manager links the home directory in a system service.
if ! systemctl is-active -q "home-manager-$ME.service"; then
  systemctl status --no-pager "home-manager-$ME.service" | tail -20 >&2 || true
  die "the links into the home directory were not made (home-manager-$ME.service)"
fi

# The sessions used to rewrite two tracked links (the wallpaper in use); they
# now keep that link in ~/.local/state. Put the tracked ones back as they are
# in git, so that the working copy is clean and later pulls cannot stop on them.
git checkout -q -- config/hypr/capsule/current-wallpaper config/hypr/meridian/current-wallpaper 2>/dev/null || true

# GitHub: nothing to register. The token is one of the secrets, and gh reads
# it from /run/secrets every time it runs (nixos/modules/github.nix), so the
# sign-in does not depend on this session's keyring and survives the reboot.
[ -r /run/secrets/github_token ] ||
  echo "note: /run/secrets/github_token is not there; gh will need 'gh auth login'" >&2

# What could not be finished is listed at the end instead of stopping here.
left=()

# --- 4. command-line tools that follow their distributors' latest ------------
# Their launchers are in ~/.local/bin (home/.local/bin); each fetches the
# program itself. Done here so that nothing is left for the first use.
say "claude, codex, opencode, wrangler, cf (latest versions)"
for tool in claude-code-update codex-update opencode-update "npm-global-tool install"; do
  # shellcheck disable=SC2086
  "$HOME/.local/bin/"$tool ||
    left+=("install a command-line tool (needs the network):  ~/.local/bin/$tool")
done

# --- 5. tailnet --------------------------------------------------------------
say "Tailscale"
if ! TS="$(command -v tailscale)"; then
  left+=("join the tailnet (tailscale was not found):  sudo tailscale up")
elif "$TS" status >/dev/null 2>&1; then
  echo "this machine is already on the tailnet"
elif [ -n "$TAILSCALE_AUTHKEY" ]; then
  echo "joining the tailnet with the auth key from 1Password"
  keyfile="$(mktemp)"
  printf '%s' "$TAILSCALE_AUTHKEY" > "$keyfile"
  if sudo "$TS" up --auth-key="file:$keyfile" --ssh && "$TS" status >/dev/null 2>&1; then
    echo "joined the tailnet"
  else
    left+=("join the tailnet (the auth key did not work):  sudo tailscale up")
  fi
  rm -f "$keyfile"
else
  echo "Sign in to Tailscale: open the address printed below in a browser (any device)."
  echo "(Ctrl-C skips this step; the rest continues.)"
  trap 'echo; echo "skipped"' INT
  sudo "$TS" up || true
  trap - INT
  "$TS" status >/dev/null 2>&1 || left+=("join the tailnet:  sudo tailscale up")
fi

# --- 6. large assets ---------------------------------------------------------
say "wallpapers and lock screen themes (too large for git)"
./fetch-assets.sh ||
  left+=("fetch the wallpapers and lock screen themes:  ./fetch-assets.sh <a machine or directory that has them>")

# --- 7. the new host, recorded in git ----------------------------------------
say "recording $HOST in git"
if [ -z "$(git status --porcelain -- "$HOST")" ]; then
  echo "already committed"
else
  ident=()
  git config user.name >/dev/null || ident+=(-c "user.name=$ME")
  git config user.email >/dev/null || ident+=(-c "user.email=$ME@$NAME")
  git "${ident[@]}" commit -q -m "hosts: add $NAME" -- "$HOST" && echo "committed $HOST" ||
    left+=("commit the new host:  git add $HOST && git commit")
fi
branch="$(git symbolic-ref -q --short HEAD || true)"
host_tree="$(git rev-parse -q --verify "HEAD:$HOST" || true)"
pushed() { # is this host definition in a branch of the origin?
  local ref
  for ref in $(git for-each-ref --format='%(refname)' refs/remotes/origin); do
    [ "$(git rev-parse -q --verify "$ref:$HOST" 2>/dev/null)" = "$host_tree" ] && return 0
  done
  return 1
}
if [ -z "$host_tree" ] || ! git remote get-url origin >/dev/null 2>&1; then
  :
elif pushed; then
  echo "already pushed"
elif [ -n "$branch" ] && git push -q origin "HEAD:refs/heads/$branch" 2>/dev/null; then
  echo "pushed to origin/$branch"
elif git push -q origin "HEAD:refs/heads/host/$NAME"; then
  # The branch itself did not take the push (protected, or it has moved on).
  echo "pushed to the branch host/$NAME of the origin: merge it from there"
else
  left+=("push the new host:  git push")
fi

say "done"
cat <<MSG
Reboot. The machine comes up in Hyprland: the default remote-desktop
receiver logs in automatically, and Hyprland is SDDM's default session
either way. Nothing has to be chosen on the login screen.

The handover itself needed 1Password (and, if the Tailscale auth key is not
in 1Password, one browser sign-in for Tailscale).
Sign-ins that cannot be copied between machines are made when each program
is first used: Claude Code, Codex, OpenCode, wrangler, Antigravity, Zed,
the browsers. gh and Tailscale are already signed in.
MSG
if [ ${#left[@]} -gt 0 ]; then
  echo
  echo "Not finished in this run (re-running $0 is safe):" >&2
  printf '  - %s\n' "${left[@]}" >&2
  exit 3
fi
