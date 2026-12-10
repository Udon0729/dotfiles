#!/usr/bin/env bash
# bootstrap.sh — the one command on a new NixOS machine.
#
#   curl -fsSL https://raw.githubusercontent.com/Udon0729/dotfiles/main/bootstrap.sh | bash
#
# Clones this repository into ~/dotfiles (or $DOTFILES_DIR) and runs
# install.sh. The repository is public and the secrets in it are encrypted
# (nixos/secrets), so nothing has to be signed in to before this runs.
#
# A fresh NixOS has no git. In that case the clone and install.sh are run
# inside `nix-shell -p git`, which the one command reaches without any
# other preparation. Credentials, when the test uses them:
#
#   DOTFILES_REPO=<url or path>   what to clone (default: this GitHub repo)
#   DOTFILES_DIR=<path>          where to put it (default: ~/dotfiles)
#   DOTFILES_BRANCH=<branch>     which branch (default: main)
set -euo pipefail

REPO="${DOTFILES_REPO:-https://github.com/Udon0729/dotfiles.git}"
DIR="${DOTFILES_DIR:-$HOME/dotfiles}"
BRANCH="${DOTFILES_BRANCH:-main}"

clone_or_update() {
  if [ -d "$DIR/.git" ]; then
    echo "updating $DIR"
    git -C "$DIR" fetch --quiet origin "$BRANCH"
    git -C "$DIR" checkout --quiet "$BRANCH"
    git -C "$DIR" pull --quiet --ff-only origin "$BRANCH"
  else
    echo "cloning into $DIR"
    git clone --quiet --branch "$BRANCH" "$REPO" "$DIR"
  fi
}

if command -v git >/dev/null 2>&1; then
  clone_or_update
  exec "$DIR/install.sh" "$@"
fi

if ! command -v nix-shell >/dev/null 2>&1; then
  echo "bootstrap: neither git nor nix-shell is on PATH" >&2
  exit 1
fi

# Build the inner command with %q so that paths with spaces or quotes survive.
q() { printf '%q' "$1"; }
args=""
for a in "$@"; do args="$args $(q "$a")"; done
if [ -d "$DIR/.git" ]; then
  action="git -C $(q "$DIR") fetch --quiet origin $(q "$BRANCH") &&
          git -C $(q "$DIR") checkout --quiet $(q "$BRANCH") &&
          git -C $(q "$DIR") pull --quiet --ff-only origin $(q "$BRANCH")"
else
  action="git clone --quiet --branch $(q "$BRANCH") $(q "$REPO") $(q "$DIR")"
fi
exec nix-shell -p git --run "$action && exec bash $(q "$DIR/install.sh")$args"
