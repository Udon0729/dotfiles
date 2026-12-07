# ◓ ポケモンテーマ: krabby でランダムなポケモンを出して fastfetch のロゴにする
# 1/64 の確率で色違い (本家よりだいぶ甘め)
_shiny=""; (( RANDOM % 64 == 0 )) && _shiny="--shiny"
_poke=$(krabby random --no-mega --no-gmax $_shiny 2>/dev/null)
_name=$(head -n1 <<<"$_poke" | sed 's/\x1b\[[0-9;]*m//g')
_art=$(tail -n +3 <<<"$_poke")
_w=$(sed 's/\x1b\[[0-9;]*m//g' <<<"$_art" | awk '{ if (length > m) m = length } END { print m }')
_h=$(wc -l <<<"$_art")
if [[ -n $_shiny ]]; then
  export POKE_ENCOUNTER="✨ あっ！ いろちがいの ${_name} が とびだしてきた！ ✨"
else
  export POKE_ENCOUNTER="あっ！ やせいの ${_name} が とびだしてきた！"
fi
printf '%s\n' "$_art" | command fastfetch -c "$TOUHOU_THEME_HOME/current/fastfetch.jsonc" \
  --logo - --logo-type file-raw --logo-width "$_w" --logo-height "$_h" "$@"
unset POKE_ENCOUNTER _shiny _poke _name _art _w _h
