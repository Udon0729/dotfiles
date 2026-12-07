#!/usr/bin/env bash
set -euo pipefail

record_dir="${1:-${HOME}/Videos/Recordings}"
cache_root="${XDG_CACHE_HOME:-$HOME/.cache}/ukishima/rec-thumbs"
mkdir -p "$cache_root"
[[ -d "$record_dir" ]] || exit 0

find "$record_dir" -maxdepth 1 -type f -name 'recording_*.mp4' -print0 |
while IFS= read -r -d '' clip; do
  name="${clip##*/}"
  thumb="$cache_root/${name%.mp4}.jpg"
  [[ -s "$thumb" ]] && continue
  tmp="${thumb}.tmp.jpg"
  if ffmpeg -y -loglevel error -ss 1 -i "$clip" -frames:v 1 \
      -vf 'scale=480:-2:force_original_aspect_ratio=decrease' "$tmp"; then
    mv -f "$tmp" "$thumb"
  else
    rm -f "$tmp"
  fi
done
