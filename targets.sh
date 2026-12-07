# Shared by sync.sh and deploy.sh: what this repo manages, and how.
# Sourced, not executed.

# ~/.config/<dir> directories mirrored to config/<dir>. A directory missing
# on one side is skipped, so rice branches can carry extra ones (the last
# line is the horizon rice's set).
CONFIG_DIRS=(hypr niri kitty noctalia fcitx5 fontconfig gtk-3.0 gtk-4.0
  qt6ct easyeffects environment.d ghostty fastfetch
  touhou-theme tmux zed krabby cava
  ironbar walker mako wlogout copyq btop matugen yazi zathura horizon)

# Single files, relative to $HOME, kept under home/.
HOME_FILES=(.gtkrc-2.0 .bashrc .profile .config/starship.toml
  .local/bin/touhou .local/bin/hypr-shell-profile
  .local/bin/monitor-brightness)

# Per-machine files, relative to ~/.config: monitor layouts and state written
# by display tools (nwg-displays, Noctalia, kanshi). They live under
# machines/<hostname>/config/ and are never shared between hosts.
HOST_FILES=(hypr/monitors.lua hypr/monitors.conf hypr/workspaces.conf
  niri/monitor.kdl niri/noctalia.kdl kanshi/config)

# Host files the compositor configs include unconditionally. A machine with
# no saved copy gets an empty one so the session still starts.
HOST_PLACEHOLDERS=(hypr/monitors.lua niri/monitor.kdl niri/noctalia.kdl)

HOST_NAME="${DOTFILES_HOST:-$(hostname)}" # override to act for another machine
HOST_DIR="machines/$HOST_NAME/config"

# Never copied in either direction: backups, caches, logs, secrets.
EXCLUDES=(--exclude='*backup*' --exclude='*.bak' --exclude='.pre-*'
  --exclude='cached_layouts' --exclude='*.log' --exclude='*.qmlc'
  --exclude='easyeffectsrc' --exclude='.git'
  --exclude='.env' --exclude='.env.*' --exclude='*.secret')

# rsync --exclude arguments that keep HOST_FILES out of config/<dir>.
host_excludes() {
  local dir="$1" f
  for f in "${HOST_FILES[@]}"; do
    [ "${f%%/*}" = "$dir" ] && printf -- '--exclude=/%s\n' "${f#*/}"
  done
  return 0
}
