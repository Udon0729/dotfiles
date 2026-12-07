#!/usr/bin/env bash
# ☯ 東方おみくじエンジン (テーマ共通)
# 現在のテーマの cards.tsv から1枚引き、omikuji.conf のルールで運勢を決める。
# source すると OMIKUJI_CARD / OMIKUJI_WORD が入る。直接実行すると表示だけする。
_od="${TOUHOU_THEME_DIR:-$HOME/.config/touhou-theme/current}"
declare -A _words=()
source "$_od/omikuji.conf"   # omikuji_rank 関数と _words を定義
IFS=$'\t' read -r _name _owner _game _stage < <(shuf -n1 "$_od/cards.tsv")
omikuji_rank                 # → _luck と _where を決める
IFS='|' read -ra _list <<< "${_words[$_luck]}"
OMIKUJI_CARD="$_luck ── $_name（$_owner・$_where）"
OMIKUJI_WORD="${_list[RANDOM % ${#_list[@]}]}"
export OMIKUJI_CARD OMIKUJI_WORD
unset _od _words _name _owner _game _stage _luck _where _list
unset -f omikuji_rank
[[ ${BASH_SOURCE[0]} == "$0" ]] && printf '%s\n  %s\n' "$OMIKUJI_CARD" "$OMIKUJI_WORD"
true
