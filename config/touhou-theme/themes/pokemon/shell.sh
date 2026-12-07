# ポケモン: fzf / ble.sh の配色
export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border=rounded \
  --prompt='󰐝 ' --pointer='▶' --marker='★' \
  --color=bg+:#2a2a30,fg+:#f0f0f0,hl:#e3350d,hl+:#ff6040,info:#ffcb05,prompt:#e3350d,pointer:#e3350d,marker:#ffcb05,border:#3d7dca,spinner:#ffcb05,header:#5ac864"
if [[ ${BLE_VERSION-} ]]; then
  ble-face auto_complete='fg=#787880,italic'
  ble-face syntax_command='fg=#e3350d,bold' command_builtin='fg=#e3350d,bold' command_file='fg=#e3350d,bold'
  ble-face command_alias='fg=#3d7dca,bold' command_function='fg=#3d7dca,bold'
  ble-face syntax_quoted='fg=#ffcb05' syntax_quotation='fg=#ffcb05'
  ble-face syntax_varname='fg=#5ac864' varname_unset='fg=#5ac864'
  ble-face syntax_error='fg=#3d7dca,underline' syntax_comment='fg=#686870,italic'
  ble-face filename_directory='fg=#f0f0f0,underline' command_directory='fg=#f0f0f0,underline'
fi

# ls (eza) の色
export EZA_COLORS="di=1;38;2;61;125;202:ex=1;38;2;227;53;13:ln=38;2;255;203;5:da=38;2;90;200;100:sn=38;2;255;203;5:sb=38;2;255;203;5:uu=38;2;227;53;13:un=38;2;227;53;13:gu=38;2;227;53;13:gn=38;2;227;53;13:ga=38;2;90;200;100:gm=38;2;255;203;5:gd=38;2;227;53;13:ur=38;2;255;203;5:uw=38;2;227;53;13:ux=1;38;2;90;200;100:ue=1;38;2;90;200;100:gr=38;2;255;203;5:gw=38;2;227;53;13:gx=38;2;90;200;100:tr=38;2;255;203;5:tw=38;2;227;53;13:tx=38;2;90;200;100:xx=38;2;104;104;112:*.md=38;2;90;200;100:*.nix=38;2;255;203;5"
