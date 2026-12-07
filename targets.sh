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
# swaync.service is a mask (-> /dev/null): Ukishima owns notifications in the
# capsule Hyprland profile and the vendor unit must not be D-Bus activated.
HOME_FILES=(.gtkrc-2.0 .bashrc .profile .config/starship.toml
  .config/systemd/user/swaync.service
  .local/bin/touhou .local/bin/hypr-shell-profile
  .local/bin/monitor-brightness)

# ~/.local/share/<dir> directories mirrored to share/<dir>: the Ukishima
# shell (pinned upstream checkout + local changes), the qylock lock screen
# wrapper, and the icon/GTK themes the session uses.
SHARE_DIRS=(quickshell/ukishima qylock-trial icons/pixelitos-dark
  icons/pixelitos-light icons/touhou themes/Noctalia-Niri)

# Session state under ~/.local/state that makes a fresh machine start out
# looking like this one (shell flags, chosen wallpaper and theme). Kept in
# state/ and installed only where missing, like host files.
STATE_FILES=(ukishima/flags.json ukishima-wallpaper ukishima-wallpaper-dir
  ukishima-wallpaper-fit hyprland-capsule/theme hyprland-capsule/wallpaper
  hyprland-capsule/wallpaper-index)

# Large binary assets, relative to $HOME. Too big for git: fetch-assets.sh
# copies them from ASSET_HOST over Tailscale SSH.
ASSET_DIRS=(Pictures/Wallpapers .local/share/qylock-trial/repo
  .local/share/qylock-trial/astronaut)
ASSET_HOST=nixos

# Secrets (SSH key and config, API keys, the GitHub token) are in git,
# encrypted with sops: nixos/secrets/manifest.nix lists them and where they
# go, nixos/modules/secrets.nix places them. secrets.sh works with these.
SOPS_FILE="${SOPS_FILE:-nixos/secrets/secrets.yaml}"
SOPS_MANIFEST="${SOPS_MANIFEST:-nixos/secrets/manifest.nix}"
# Where the age private key that decrypts them is installed (root only).
SOPS_KEY_FILE="${SOPS_KEY_FILE:-/var/lib/sops-nix/key.txt}"
# Where that key is kept: a 1Password item, read as
# op://$SOPS_OP_VAULT/$SOPS_OP_ITEM/$SOPS_OP_FIELD.
SOPS_OP_VAULT="${SOPS_OP_VAULT:-Private}"
SOPS_OP_ITEM="${SOPS_OP_ITEM:-dotfiles-sops-age-key}"
SOPS_OP_FIELD="${SOPS_OP_FIELD:-password}"

# Upstream of qylock-trial/repo, used when ASSET_HOST cannot be reached.
QYLOCK_URL=https://github.com/Darkkal44/qylock.git
QYLOCK_REV=c2933f27b655a999911e6699e1b2c67e59cbd428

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

# rsync --exclude arguments for a share dir: the parts that are assets,
# screenshots or links into the Nix store rather than configuration.
share_excludes() {
  case "$1" in
    qylock-trial)
      printf -- '--exclude=%s\n' /repo /astronaut '/gc-*' '/*.png' ;;
  esac
  return 0
}

# rsync --exclude arguments that keep HOST_FILES out of config/<dir>.
host_excludes() {
  local dir="$1" f
  for f in "${HOST_FILES[@]}"; do
    [ "${f%%/*}" = "$dir" ] && printf -- '--exclude=/%s\n' "${f#*/}"
  done
  return 0
}
