#!/usr/bin/env bash
# fetch-assets.sh — copy what is deliberately not in git from the machine
# that has it: large assets (wallpapers, qylock themes) and private files
# (SSH key and config, API keys).
#
# Usage:
#   ./fetch-assets.sh              # from ASSET_HOST (targets.sh) over Tailscale SSH
#   ./fetch-assets.sh <host>       # from another host
#   ./fetch-assets.sh /some/path   # from a mounted copy of a home directory
#   ./fetch-assets.sh -n ...       # show what would be copied
#
# Safe to re-run: only missing or changed files are transferred, and nothing
# on this machine is deleted. Private files are only copied where missing,
# so a key that already exists here is never replaced.
set -uo pipefail
cd "$(dirname "$0")"
source ./targets.sh

DRY=()
SRC="$ASSET_HOST"
for arg in "$@"; do
  case "$arg" in
    -n|--dry-run) DRY=(--dry-run) ;;
    *) SRC="$arg" ;;
  esac
done

if [ "$SRC" = "$(hostname)" ]; then
  echo "this machine is the asset source ($SRC); nothing to fetch"
  exit 0
fi

case "$SRC" in
  /*) prefix="${SRC%/}/"; RSH=() ;;
  *)  prefix="$SRC:"
      RSH=(-e "ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10") ;;
esac

failed=()
for d in "${ASSET_DIRS[@]}"; do
  echo "==> $d"
  mkdir -p "$HOME/$d"
  if ! rsync -a --partial --info=stats1,progress2 --exclude='.git' \
      "${DRY[@]}" "${RSH[@]}" "$prefix$d/" "$HOME/$d/"; then
    failed+=("$d")
  fi
done

echo "==> SSH key, SSH config and local secrets"
umask 077
mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
for f in "${SECRET_FILES[@]}"; do
  if [ -e "$HOME/$f" ]; then
    echo "kept existing ~/$f"
    continue
  fi
  mkdir -p "$HOME/$(dirname "$f")"
  rc=0
  rsync -a --ignore-missing-args --ignore-existing \
    "${DRY[@]}" "${RSH[@]}" "$prefix$f" "$HOME/$f" 2>/dev/null || rc=$?
  # 23/24: the file (or its directory) is not on the source — not an error.
  case "$rc" in
    0|23|24)
      if [ -e "$HOME/$f" ]; then echo "copied ~/$f"
      elif [ ${#DRY[@]} -eq 0 ]; then echo "not on source: $f"; fi ;;
    *) failed+=("$f") ;;
  esac
done
umask 022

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
  echo "check that '$SRC' is reachable (tailscale status) and re-run $0" >&2
  exit 1
fi
echo "assets are in place"
