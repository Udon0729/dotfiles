#!/usr/bin/env bash
# くっきり表示 (kitty 画像方式) が出ない原因を調べる
T=$HOME/.config/touhou-theme
echo "1) TERM=$TERM  TERM_PROGRAM=${TERM_PROGRAM-}  TMUX=${TMUX-}  theme=$(readlink "$T/current")"
echo "   画像ファイル: $(compgen -G "$T/current/logo-image.*")"

echo "2) ターミナルへの問い合わせ (返事をそのまま表示):"
old=$(stty -g)
stty -echo -icanon min 0 time 0
printf '\e_Gi=31,s=1,v=1,a=q,t=d,f=24;AAAA\e\\\e[c' > /dev/tty
IFS= read -rs -d c -t 2 resp < /dev/tty
stty "$old"
printf '   返事: %q\n' "$resp"
[[ $resp == *"_Gi=31;OK"* ]] && echo "   → 画像対応: yes" || echo "   → 画像対応: no"

echo "3) 画面のピクセルサイズ (0 だと fastfetch が別途問い合わせる):"
python3 -c 'import fcntl,termios,struct; r,c,x,y=struct.unpack("HHHH",fcntl.ioctl(1,termios.TIOCGWINSZ,b"\0"*8)); print(f"   {c}x{r} 文字, {x}x{y} px")'

echo "4) 画像を強制的に表示してみる:"
fastfetch -c none --logo-type kitty --logo "$(compgen -G "$T/current/logo-image.*")" \
  --logo-width 20 --logo-height 10 -s title
