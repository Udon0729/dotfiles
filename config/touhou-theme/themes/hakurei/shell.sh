# 博麗神社: fzf / ble.sh の配色
export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border=rounded \
  --prompt='☯ ' --pointer='⛩' --marker='✦' \
  --color=bg+:#3a2a2e,fg+:#f8f4ec,hl:#de2938,hl+:#ff5a66,info:#c9a14a,prompt:#de2938,pointer:#de2938,marker:#c9a14a,border:#de2938,spinner:#c9a14a,header:#f3b5ba"
if [[ ${BLE_VERSION-} ]]; then
  ble-face auto_complete='fg=#8a7a7c,italic'
  ble-face syntax_command='fg=#de2938,bold' command_builtin='fg=#de2938,bold' command_file='fg=#de2938,bold'
  ble-face command_alias='fg=#ff6b75,bold' command_function='fg=#ff6b75,bold'
  ble-face syntax_quoted='fg=#c9a14a' syntax_quotation='fg=#c9a14a'
  ble-face syntax_varname='fg=#f3b5ba' varname_unset='fg=#f3b5ba'
  ble-face syntax_error='fg=#c9a14a,underline' syntax_comment='fg=#7a6a6c,italic'
  ble-face filename_directory='fg=#f8f4ec,underline' command_directory='fg=#f8f4ec,underline'
fi

# ls (eza) の色
export EZA_COLORS="di=1;38;2;248;244;236:ex=1;38;2;222;41;56:ln=38;2;201;161;74:da=38;2;243;181;186:sn=38;2;201;161;74:sb=38;2;201;161;74:uu=38;2;222;41;56:un=38;2;222;41;56:gu=38;2;222;41;56:gn=38;2;222;41;56:ga=38;2;143;191;127:gm=38;2;201;161;74:gd=38;2;255;90;102:ur=38;2;201;161;74:uw=38;2;222;41;56:ux=1;38;2;143;191;127:ue=1;38;2;143;191;127:gr=38;2;201;161;74:gw=38;2;222;41;56:gx=38;2;143;191;127:tr=38;2;201;161;74:tw=38;2;222;41;56:tx=38;2;143;191;127:xx=38;2;122;106;108:*.md=38;2;143;191;127:*.nix=38;2;201;161;74"
