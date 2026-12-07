#!/usr/bin/env bash
# AA の候補を並べて表示する
cd "$(dirname "$0")"
for f in *.txt; do
  printf '\n\e[1m== %s ==\e[0m\n' "${f%.txt}"
  cat "$f"
done
echo
