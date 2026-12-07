#!/usr/bin/env bash
# setup.sh — bring a freshly installed NixOS machine to this desktop,
# Hyprland session included, in one run.
#
# Usage:
#   ./setup.sh <hostname>               # everything
#   ./setup.sh <hostname> --build-only  # create the host and build it, change nothing else
#
# Steps (each is skipped when already done, so re-running is safe):
#   1. nixos/hosts/<hostname>/ — created from the template with this
#      machine's hardware configuration if it does not exist yet
#   2. fetch the key that decrypts the secrets in nixos/secrets/ from
#      1Password (one sign-in) and install it for root
#   3. build and switch to the NixOS configuration, mirror it to /etc/nixos;
#      this places the SSH key and config, the API key and the GitHub token
#   4. join the tailnet (interactive login the first time)
#   5. deploy the user session: ~/.config, home files, Ukishima, qylock,
#      icons, session state, monitor placeholders
#   6. fetch wallpapers and qylock themes from the asset host
set -euo pipefail
cd "$(dirname "$0")"
REPO="$(pwd)"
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
die() { echo "setup: $*" >&2; exit 1; }

[ -n "$NAME" ] || die "usage: $0 <hostname> [--build-only]"
[[ "$NAME" =~ ^[a-z][a-z0-9-]*$ ]] || die "hostname must be lowercase letters, digits and '-'"
[ "$NAME" != _template ] || die "pick a real hostname"
[ -e /etc/NIXOS ] || die "this is not NixOS"
[ "$(id -u)" != 0 ] || die "run as your user, not root (sudo is used where needed)"
# The configuration declares this user and several paths name it.
[ "$USER" = munaoka ] || die "log in as 'munaoka' (the configuration is written for that user)"
[ -d /sys/firmware/efi ] || die "the shared configuration boots with systemd-boot and needs UEFI"
command -v git >/dev/null || die "git is needed: run inside 'nix-shell -p git'"

export NIX_CONFIG="experimental-features = nix-command flakes"
if command -v gh >/dev/null && token="$(gh auth token 2>/dev/null)"; then
  NIX_CONFIG+=$'\n'"access-tokens = github.com=$token"
fi

HOST="nixos/hosts/$NAME"
root_uuid="$(findmnt -no UUID /)"

# --- 1. host definition ------------------------------------------------------
if [ -d "$HOST" ]; then
  say "host '$NAME' already defined"
  grep -q "$root_uuid" "$HOST/hardware-configuration.nix" || die \
    "$HOST describes a different machine (its disks are not this one's).
       Choose another hostname for this PC."
else
  say "defining host '$NAME' from the template"
  cp -r nixos/hosts/_template "$HOST"
  sudo nixos-generate-config --show-hardware-config > "$HOST/hardware-configuration.nix"

  # stateVersion records the release this machine was installed with.
  state="$(sed -n 's/^[[:space:]]*system\.stateVersion[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' \
    /etc/nixos/configuration.nix 2>/dev/null | head -1 || true)"
  [ -n "$state" ] || state="$(nixos-version | cut -d. -f1,2)"

  sed -i "s/networking.hostName = \"CHANGE-ME\"/networking.hostName = \"$NAME\"/
          s/system.stateVersion = \"CHANGE-ME\"/system.stateVersion = \"$state\"/" "$HOST/default.nix"
  grep -q "\"$NAME\"" nixos/flake.nix ||
    sed -i "s/^\( *hosts = \[.*\) \];/\1 \"$NAME\" ];/" nixos/flake.nix
  grep -q "\"$NAME\"" nixos/flake.nix || die "could not add $NAME to nixos/flake.nix"
  echo "created $HOST (stateVersion $state)"
fi
git add -A nixos # flakes only see files git knows about

# --- 2. secrets key ----------------------------------------------------------
# The system decrypts nixos/secrets/ when it is activated, so the key has to
# be in place before the switch. A build alone does not need it.
if [ "$BUILD_ONLY" = 0 ]; then
  say "key for the encrypted secrets (1Password)"
  ./secrets.sh unlock || die "the secrets key is not installed.
       Re-run $0 $NAME, or install the key by hand: ./secrets.sh unlock <key-file>"
fi

# --- 3. system ---------------------------------------------------------------
say "building the system (this can take a while the first time)"
system="$(nix build --no-link --print-out-paths \
  "$REPO/nixos#nixosConfigurations.$NAME.config.system.build.toplevel")"
echo "$system"

if [ "$BUILD_ONLY" = 1 ]; then
  say "build only: nothing was activated"
  exit 0
fi

if [ "$(readlink -f /run/current-system)" = "$system" ]; then
  echo "already running this system"
else
  say "switching to the new system"
  sudo nix-env --profile /nix/var/nix/profiles/system --set "$system"
  sudo "$system/bin/switch-to-configuration" switch ||
    echo "some units failed to switch; they will be right after a reboot"
fi
export PATH="/run/current-system/sw/bin:/run/wrappers/bin:$PATH"

# Deploy and sync name per-machine files by hostname; the running hostname
# may still be the installer's until reboot.
export DOTFILES_HOST="$NAME"

./deploy.sh nixos | sed 's/^/  /'

# The GitHub token is decrypted to /run/secrets; gh keeps its own copy.
if ! gh auth status >/dev/null 2>&1 && [ -r /run/secrets/github_token ]; then
  gh auth login --hostname github.com --git-protocol https --with-token \
      < /run/secrets/github_token && gh auth setup-git &&
    echo "signed in to GitHub (gh)" || echo "gh sign-in failed; run 'gh auth login' later"
fi

# --- 4. tailnet --------------------------------------------------------------
say "Tailscale"
if tailscale status >/dev/null 2>&1; then
  echo "already connected"
else
  sudo tailscale up || echo "not connected; run 'sudo tailscale up' later"
fi

# --- 5. user session ---------------------------------------------------------
say "deploying the user session"
./deploy.sh | grep -v '^deployed ~/\.config/' | sed 's/^/  /'
systemctl --user daemon-reload 2>/dev/null || true

# --- 6. assets ---------------------------------------------------------------
say "fetching wallpapers and lock screen themes from $ASSET_HOST"
./fetch-assets.sh || assets_failed=1

say "done"
cat <<MSG
Reboot, then pick "Hyprland" in the session menu on the login screen
(SDDM remembers the choice).

Still by hand:
  - arrange displays with nwg-displays, then ./sync.sh and commit, so this
    machine's layout is saved under machines/$NAME/
  - commit and push the new host:  git add -A && git commit && git push
  - sign in again where the login cannot be copied between machines:
    claude, codex, wrangler, Antigravity, Zed, the browser
MSG
[ -z "${assets_failed:-}" ] ||
  echo "  - wallpapers and lock screen themes were not fetched: once Tailscale is up, run ./fetch-assets.sh"
