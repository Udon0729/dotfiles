# ☯ テーマ切り替え (東方 / ポケモン / 魔法使いの夜 …) (~/.bashrc から source される)
#   theme            … 今のテーマと一覧を表示
#   theme <名前>     … テーマを切り替え (例: theme koumakan / theme hakurei / theme aoko / theme alice)
#   omikuji          … おみくじ (運命占い) を引き直す

TOUHOU_THEME_HOME="$HOME/.config/touhou-theme"
[[ -e $TOUHOU_THEME_HOME/current ]] || ln -sfn themes/hakurei "$TOUHOU_THEME_HOME/current"

# starship と fastfetch は current/ を指すリンク経由で読む
export STARSHIP_CONFIG="$TOUHOU_THEME_HOME/current/starship.toml"
source "$TOUHOU_THEME_HOME/current/shell.sh"

# ── ターミナル自体の配色 (背景・文字・カーソル・16色) をテーマに合わせる ──
# OSC 制御コードで ghostty / kitty などに直接指示する (SSH 越しでも効く)。
# tmux の中では外側のターミナルに任せる。
_touhou_term_colors() {
  [[ -t 1 && -z ${TMUX-} ]] || return 0
  local f="$TOUHOU_THEME_HOME/current/term-colors" line kv k v out=""
  local ESC=$'\e' ST=$'\e\\'
  [[ -f $f ]] || return 0
  while read -r line; do
    [[ $line == \#* ]] && continue          # コメント行 (色の # とは区別する)
    for kv in $line; do
      k=${kv%%=*}; v=${kv#*=}
      case $k in
        bg)     out+="${ESC}]11;${v}${ST}" ;;
        fg)     out+="${ESC}]10;${v}${ST}" ;;
        cursor) out+="${ESC}]12;${v}${ST}" ;;
        c[0-9]|c1[0-5]) out+="${ESC}]4;${k#c};${v}${ST}" ;;
      esac
    done
  done < "$f"
  printf '%s' "$out"
  _TOUHOU_COLORS_SET=1
}
# このシェルが配色を変えたなら、終了時に ghostty の元の配色へ戻す
_touhou_term_colors_reset() {
  [[ -n ${_TOUHOU_COLORS_SET-} && -t 1 ]] && printf '\e]104\e\\\e]110\e\\\e]111\e\\\e]112\e\\'
}
if [[ $- == *i* ]]; then
  _touhou_term_colors
  trap _touhou_term_colors_reset EXIT
fi

fastfetch() {
  # テーマが独自の起動方法 (fetch.sh) を持っていればそちらを使う
  if [[ -f $TOUHOU_THEME_HOME/current/fetch.sh ]]; then
    source "$TOUHOU_THEME_HOME/current/fetch.sh" "$@"
    return
  fi
  # おみくじはテーマが持っているときだけ引く (魔法使いの夜のテーマには無い)
  [[ -f $TOUHOU_THEME_HOME/current/omikuji.conf ]] && source "$TOUHOU_THEME_HOME/omikuji.sh"
  [[ -z $TMUX ]] && _touhou_has_kitty_gfx   # 画面に直接問い合わせるので $(...) の外で先に判定
  command fastfetch -c "$TOUHOU_THEME_HOME/current/fastfetch.jsonc" $(_touhou_logo_args) "$@"
  unset OMIKUJI_CARD OMIKUJI_WORD
}

# テーマに logo-image.* (画像) があり、ターミナルが kitty 画像方式に対応していれば
# ブロック文字の代わりに画像をそのまま (くっきり) 表示する。
# tmux の中や対応していないターミナルでは今までどおり logo.txt を使う。
_touhou_logo_args() {
  local img
  img=$(compgen -G "$TOUHOU_THEME_HOME/current/logo-image.*" | head -n1)
  [[ -n $img && -z $TMUX ]] && _touhou_has_kitty_gfx || return 0
  printf '%s\n' --logo-type kitty --logo "$img"
}

# ターミナルが kitty 画像方式に対応しているか調べる (結果はシェルごとに覚える)。
# SSH 越しだと ghostty でも TERM=xterm-256color になるので、名前ではなく
# ターミナルに直接問い合わせる: 画像の問い合わせ + DA1 を送り、
# DA1 の返事より先に「OK」が返ってきたら対応している。
_touhou_has_kitty_gfx() {
  if [[ -z ${TOUHOU_KITTY_GFX-} ]]; then
    TOUHOU_KITTY_GFX=no
    case "$TERM:${TERM_PROGRAM-}" in
      xterm-kitty:*|xterm-ghostty:*|*:ghostty) TOUHOU_KITTY_GFX=yes ;;
      *)
        if [[ -t 0 && -t 1 ]]; then
          local old resp=""
          old=$(stty -g)
          stty -echo -icanon min 0 time 0
          printf '\e_Gi=31,s=1,v=1,a=q,t=d,f=24;AAAA\e\\\e[c' > /dev/tty
          IFS= read -rs -d c -t 1 resp < /dev/tty || true
          stty "$old"
          [[ $resp == *"_Gi=31;OK"* ]] && TOUHOU_KITTY_GFX=yes
        fi ;;
    esac
    export TOUHOU_KITTY_GFX
  fi
  [[ $TOUHOU_KITTY_GFX == yes ]]
}

# おみくじ (テーマにおみくじが無ければ fastfetch ごと引き直す)
omikuji() {
  if [[ -f $TOUHOU_THEME_HOME/current/omikuji.conf ]]; then
    "$TOUHOU_THEME_HOME/omikuji.sh"
  else
    fastfetch
  fi
}

theme() {
  local cur; cur=$(basename "$(readlink "$TOUHOU_THEME_HOME/current")")
  if [[ -z $1 ]]; then
    local t
    for t in "$TOUHOU_THEME_HOME"/themes/*/; do
      t=$(basename "$t")
      [[ $t == "$cur" ]] && echo "  ● $t" || echo "  ○ $t"
    done
    return
  fi
  if [[ ! -d $TOUHOU_THEME_HOME/themes/$1 ]]; then
    echo "そんなテーマはないよ: $1"; theme; return 1
  fi
  ln -sfn "themes/$1" "$TOUHOU_THEME_HOME/current"
  source "$TOUHOU_THEME_HOME/current/shell.sh"
  _touhou_term_colors
  # tmux が動いていれば、ステータスバーもその場で切り替える
  command -v tmux >/dev/null && tmux source-file -q "$TOUHOU_THEME_HOME/current/tmux.conf" 2>/dev/null
  clear; fastfetch
}
_theme_complete() {
  COMPREPLY=($(compgen -W "$(ls "$TOUHOU_THEME_HOME/themes")" -- "${COMP_WORDS[1]}"))
}
complete -F _theme_complete theme
