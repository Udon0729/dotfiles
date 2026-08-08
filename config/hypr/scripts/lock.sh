#!/usr/bin/env bash

# Source and initialize quickshell dynamic caching
source "$(dirname "${BASH_SOURCE[0]}")/caching.sh"
qs_ensure_cache "lock"

lock_qml="$HOME/.config/hypr/scripts/quickshell/Lock.qml"
if pgrep -f "quickshell -p $lock_qml" >/dev/null; then
    exit 0
fi
exec quickshell -p "$lock_qml"
