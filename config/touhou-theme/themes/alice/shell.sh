# 久遠寺有珠: fzf / ble.sh の配色
export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border=sharp \
  --prompt='☽ ' --pointer='❧' --marker='❦' \
  --color=bg+:#1c1826,fg+:#f2eef6,hl:#c9a86a,hl+:#e6cb94,info:#9a7fc0,prompt:#c9a86a,pointer:#b8475e,marker:#6f8fc8,border:#544c66,spinner:#9a7fc0,header:#6f8fc8"
if [[ ${BLE_VERSION-} ]]; then
  ble-face auto_complete='fg=#544c66,italic'
  ble-face syntax_command='fg=#c9a86a,bold' command_builtin='fg=#c9a86a,bold' command_file='fg=#c9a86a,bold'
  ble-face command_alias='fg=#9a7fc0,bold' command_function='fg=#9a7fc0,bold'
  ble-face syntax_quoted='fg=#7fa98a' syntax_quotation='fg=#7fa98a'
  ble-face syntax_varname='fg=#98b4e6' varname_unset='fg=#98b4e6'
  ble-face syntax_error='fg=#b8475e,underline' syntax_comment='fg=#544c66,italic'
  ble-face filename_directory='fg=#cfc8d8,underline' command_directory='fg=#cfc8d8,underline'
fi

# ls (eza) の色
export EZA_COLORS="di=1;38;2;154;127;192:ex=1;38;2;184;71;94:ln=38;2;201;168;106:da=38;2;168;214;220:sn=38;2;201;168;106:sb=38;2;201;168;106:uu=38;2;184;71;94:un=38;2;184;71;94:gu=38;2;184;71;94:gn=38;2;184;71;94:ga=38;2;127;169;138:gm=38;2;201;168;106:gd=38;2;222;112;136:ur=38;2;201;168;106:uw=38;2;184;71;94:ux=1;38;2;127;169;138:ue=1;38;2;127;169;138:gr=38;2;201;168;106:gw=38;2;184;71;94:gx=38;2;127;169;138:tr=38;2;201;168;106:tw=38;2;184;71;94:tx=38;2;127;169;138:xx=38;2;84;76;102:*.md=38;2;127;169;138:*.nix=38;2;201;168;106"
