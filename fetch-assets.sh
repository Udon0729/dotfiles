#!/usr/bin/env bash
# fetch-assets.sh — copy the large assets that are deliberately not in git
# (wallpapers, qylock themes) from a machine that has them. Secrets do
# not travel this way: they are in git, encrypted (see secrets.sh).
#
# Usage:
#   ./fetch-assets.sh              # from the machine on the tailnet that has them
#   ./fetch-assets.sh <host>       # from that machine over SSH (Tailscale SSH)
#   ./fetch-assets.sh /some/path   # from a mounted copy of a home directory
#   ./fetch-assets.sh -n ...       # show what would be copied
#
# With no argument the source is ASSET_SOURCE from targets.sh (or
# DOTFILES_ASSET_SOURCE in the environment). When that is empty too, the
# machines on the tailnet are asked in turn and the first one that has the
# assets is used. install.sh runs this as its last step.
#
# Safe to re-run: only missing or changed files are transferred, and nothing
# on this machine is deleted.
set -uo pipefail
cd "$(dirname "$0")"
source ./targets.sh

DRY=()
SRC="$ASSET_SOURCE"
for arg in "$@"; do
  case "$arg" in
    -n|--dry-run) DRY=(--dry-run) ;;
    *) SRC="$arg" ;;
  esac
done

SSH=(ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10)

# Print the first machine on the tailnet that is online and has the first
# asset directory in the home of the user of the same name as here.
find_source() {
  local peer peers
  command -v tailscale >/dev/null || { echo "tailscale is not installed" >&2; return 1; }
  # Addresses, not names: a machine that does not use the tailnet's DNS
  # (--accept-dns=false) cannot resolve the names.
  peers="$(tailscale status --json 2>/dev/null | jq -r '
    .Peer // {} | to_entries[] | .value
    | select(.Online == true and (.OS == "linux" or .OS == "macOS"))
    | (.TailscaleIPs // [])[0] // empty')" ||
    { echo "this machine is not on the tailnet (tailscale status failed)" >&2; return 1; }
  for peer in $peers; do
    echo "asking $peer" >&2
    if "${SSH[@]}" -o BatchMode=yes "$peer" "test -d $(printf %q "${ASSET_DIRS[0]}")" </dev/null; then
      echo "$peer"
      return 0
    fi
  done
  echo "no machine on the tailnet has ~/${ASSET_DIRS[0]} for user $(id -un)" >&2
  return 1
}

if [ -z "$SRC" ]; then
  echo "==> looking on the tailnet for a machine that has the assets"
  SRC="$(find_source)" || SRC=""
  [ -z "$SRC" ] || echo "found: $SRC"
fi
if [ -n "$SRC" ] && [ "$SRC" = "$(hostname)" ]; then
  echo "this machine is the asset source ($SRC); nothing to fetch"
  exit 0
fi
# No other machine has them, but this one does: it is the one the others
# fetch from.
if [ -z "$SRC" ]; then
  have=1
  for d in "${ASSET_DIRS[@]}"; do
    [ -n "$(ls -A "$HOME/$d" 2>/dev/null)" ] || have=0
  done
  if [ "$have" = 1 ]; then
    echo "the assets are already on this machine; nothing to fetch"
    exit 0
  fi
fi

case "$SRC" in
  /*) prefix="${SRC%/}/"; RSH=() ;;
  *)  prefix="$SRC:"
      RSH=(-e "${SSH[*]}") ;;
esac

failed=()
for d in "${ASSET_DIRS[@]}"; do
  echo "==> $d"
  mkdir -p "$HOME/$d"
  if [ -z "$SRC" ]; then
    echo "no source"
    failed+=("$d")
  elif ! rsync -a --partial --info=stats1,progress2 --exclude='.git' \
      "${DRY[@]}" "${RSH[@]}" "$prefix$d/" "$HOME/$d/"; then
    failed+=("$d")
  fi
done

# qylock's themes can also come straight from upstream at the pinned commit.
repo=".local/share/qylock-trial/repo"
if [[ " ${failed[*]} " == *" $repo "* ]] && [ ${#DRY[@]} -eq 0 ] \
    && [ ! -d "$HOME/$repo/themes" ]; then
  echo "==> $repo: source unavailable, fetching $QYLOCK_REV from upstream"
  tmp="$(mktemp -d)"
  if git -C "$tmp" init -q \
      && git -C "$tmp" fetch -q --depth 1 "$QYLOCK_URL" "$QYLOCK_REV" \
      && git -C "$tmp" checkout -q FETCH_HEAD; then
    rm -rf "$tmp/.git"
    cp -a "$tmp/." "$HOME/$repo/"
    failed=("${failed[@]/$repo}")
  fi
  rm -rf "$tmp"
fi

missing=()
for d in "${failed[@]}"; do [ -n "$d" ] && missing+=("$d"); done
if [ ${#missing[@]} -gt 0 ]; then
  echo
  echo "could not fetch: ${missing[*]}" >&2
  if [ -n "$SRC" ]; then
    echo "check that '$SRC' is reachable (tailscale status) and re-run $0" >&2
  else
    echo "name a source: $0 <host, user@host or directory>, or set ASSET_SOURCE in targets.sh" >&2
  fi
  exit 1
fi
echo "assets are in place"
