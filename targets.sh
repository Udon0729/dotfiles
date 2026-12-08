# Shared by install.sh, secrets.sh and fetch-assets.sh. Sourced, not executed.
#
# What goes where in the home directory is not listed here: the NixOS
# configuration links it (nixos/modules/home.nix).

# Large binary assets, relative to $HOME. Too big for git: fetch-assets.sh
# copies them from a machine that has them.
ASSET_DIRS=(Pictures/Wallpapers .local/share/qylock-trial/repo
  .local/share/qylock-trial/astronaut)

# Secrets (SSH key and config, API keys, the GitHub token) are in git,
# encrypted with sops: nixos/secrets/manifest.nix lists them and where they
# go, nixos/modules/secrets.nix places them. secrets.sh works with these.
SOPS_FILE="${SOPS_FILE:-nixos/secrets/secrets.yaml}"
SOPS_MANIFEST="${SOPS_MANIFEST:-nixos/secrets/manifest.nix}"
# Where the age private key that decrypts them is installed (root only).
SOPS_KEY_FILE="${SOPS_KEY_FILE:-/var/lib/sops-nix/key.txt}"
# Where that key is kept: a 1Password item, found by its title (and vault,
# when SOPS_OP_VAULT is set).
SOPS_OP_VAULT="${SOPS_OP_VAULT:-}" # empty: the account's default vault
SOPS_OP_ITEM="${SOPS_OP_ITEM:-dotfiles-sops-age-key}"
SOPS_OP_FIELD="${SOPS_OP_FIELD:-password}"

# Upstream of qylock-trial/repo, used when the asset source cannot be reached.
QYLOCK_URL=https://github.com/Darkkal44/qylock.git
QYLOCK_REV=c2933f27b655a999911e6699e1b2c67e59cbd428
