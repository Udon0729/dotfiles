# 守矢神社: fzf / ble.sh の配色
export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border=rounded \
  --prompt='🐸 ' --pointer='⛩' --marker='✦' \
  --color=bg+:#24302a,fg+:#f5f5f0,hl:#5ab96e,hl+:#8fd49a,info:#bea050,prompt:#5ab96e,pointer:#c8553d,marker:#bea050,border:#4a90d9,spinner:#bea050,header:#4a90d9"
if [[ ${BLE_VERSION-} ]]; then
  ble-face auto_complete='fg=#6f8274,italic'
  ble-face syntax_command='fg=#5ab96e,bold' command_builtin='fg=#5ab96e,bold' command_file='fg=#5ab96e,bold'
  ble-face command_alias='fg=#4a90d9,bold' command_function='fg=#4a90d9,bold'
  ble-face syntax_quoted='fg=#bea050' syntax_quotation='fg=#bea050'
  ble-face syntax_varname='fg=#8fd49a' varname_unset='fg=#8fd49a'
  ble-face syntax_error='fg=#c8553d,underline' syntax_comment='fg=#5f6f64,italic'
  ble-face filename_directory='fg=#f5f5f0,underline' command_directory='fg=#f5f5f0,underline'
fi

# ls (eza) の色
export EZA_COLORS="di=1;38;2;74;144;217:ex=1;38;2;90;185;110:ln=38;2;190;160;80:da=38;2;143;212;154:sn=38;2;190;160;80:sb=38;2;190;160;80:uu=38;2;90;185;110:un=38;2;90;185;110:gu=38;2;90;185;110:gn=38;2;90;185;110:ga=38;2;90;185;110:gm=38;2;190;160;80:gd=38;2;200;85;61:ur=38;2;190;160;80:uw=38;2;200;85;61:ux=1;38;2;90;185;110:ue=1;38;2;90;185;110:gr=38;2;190;160;80:gw=38;2;200;85;61:gx=38;2;90;185;110:tr=38;2;190;160;80:tw=38;2;200;85;61:tx=38;2;90;185;110:xx=38;2;95;111;100:*.md=38;2;90;185;110:*.nix=38;2;190;160;80"
