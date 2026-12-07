# 蒼崎青子: fzf / ble.sh の配色
export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border=rounded \
  --prompt='✦ ' --pointer='★' --marker='✧' \
  --color=bg+:#16203a,fg+:#f0f6ff,hl:#4a9eff,hl+:#62d4ff,info:#f2b25c,prompt:#4a9eff,pointer:#e0604a,marker:#62d4ff,border:#1f6fd6,spinner:#62d4ff,header:#e0604a"
if [[ ${BLE_VERSION-} ]]; then
  ble-face auto_complete='fg=#56678f,italic'
  ble-face syntax_command='fg=#4a9eff,bold' command_builtin='fg=#4a9eff,bold' command_file='fg=#4a9eff,bold'
  ble-face command_alias='fg=#62d4ff,bold' command_function='fg=#62d4ff,bold'
  ble-face syntax_quoted='fg=#f2b25c' syntax_quotation='fg=#f2b25c'
  ble-face syntax_varname='fg=#ff8672' varname_unset='fg=#ff8672'
  ble-face syntax_error='fg=#e0604a,underline' syntax_comment='fg=#56678f,italic'
  ble-face filename_directory='fg=#d5deee,underline' command_directory='fg=#d5deee,underline'
fi

# ls (eza) の色
export EZA_COLORS="di=1;38;2;74;158;255:ex=1;38;2;224;96;74:ln=38;2;242;178;92:da=38;2;134;232;248:sn=38;2;242;178;92:sb=38;2;242;178;92:uu=38;2;224;96;74:un=38;2;224;96;74:gu=38;2;224;96;74:gn=38;2;224;96;74:ga=38;2;111;207;151:gm=38;2;242;178;92:gd=38;2;255;134;114:ur=38;2;242;178;92:uw=38;2;224;96;74:ux=1;38;2;111;207;151:ue=1;38;2;111;207;151:gr=38;2;242;178;92:gw=38;2;224;96;74:gx=38;2;111;207;151:tr=38;2;242;178;92:tw=38;2;224;96;74:tx=38;2;111;207;151:xx=38;2;70;85;122:*.md=38;2;111;207;151:*.nix=38;2;242;178;92"
