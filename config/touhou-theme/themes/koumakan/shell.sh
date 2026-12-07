# 紅魔館: fzf / ble.sh の配色
export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border=rounded \
  --prompt='🦇 ' --pointer='☾' --marker='✦' \
  --color=bg+:#2a1420,fg+:#d8dbe2,hl:#c8102e,hl+:#ff4060,info:#d4af37,prompt:#c8102e,pointer:#c8102e,marker:#d4af37,border:#6a4a8c,spinner:#d4af37,header:#a078c8"
if [[ ${BLE_VERSION-} ]]; then
  ble-face auto_complete='fg=#7a6478,italic'
  ble-face syntax_command='fg=#c8102e,bold' command_builtin='fg=#c8102e,bold' command_file='fg=#c8102e,bold'
  ble-face command_alias='fg=#a078c8,bold' command_function='fg=#a078c8,bold'
  ble-face syntax_quoted='fg=#d4af37' syntax_quotation='fg=#d4af37'
  ble-face syntax_varname='fg=#f0b8c4' varname_unset='fg=#f0b8c4'
  ble-face syntax_error='fg=#6eb478,underline' syntax_comment='fg=#6a5a70,italic'
  ble-face filename_directory='fg=#d8dbe2,underline' command_directory='fg=#d8dbe2,underline'
fi

# ls (eza) の色
export EZA_COLORS="di=1;38;2;160;120;200:ex=1;38;2;200;16;46:ln=38;2;212;175;55:da=38;2;240;184;196:sn=38;2;212;175;55:sb=38;2;212;175;55:uu=38;2;200;16;46:un=38;2;200;16;46:gu=38;2;200;16;46:gn=38;2;200;16;46:ga=38;2;110;180;120:gm=38;2;212;175;55:gd=38;2;255;64;96:ur=38;2;212;175;55:uw=38;2;200;16;46:ux=1;38;2;110;180;120:ue=1;38;2;110;180;120:gr=38;2;212;175;55:gw=38;2;200;16;46:gx=38;2;110;180;120:tr=38;2;212;175;55:tw=38;2;200;16;46:tx=38;2;110;180;120:xx=38;2;106;90;112:*.md=38;2;110;180;120:*.nix=38;2;212;175;55"
