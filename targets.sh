# Shared by install.sh, secrets.sh and fetch-assets.sh. Sourced, not executed.
#
# What goes where in the home directory is not listed here: the NixOS
# configuration links it (nixos/modules/home.nix).

# Large binary assets, relative to $HOME. Too big for git: fetch-assets.sh
# copies them from a machine that has them.
ASSET_DIRS=(Pictures/Wallpapers .local/share/qylock-trial/repo
  .local/share/qylock-trial/astronaut)

# Where fetch-assets.sh copies them from: a machine on the tailnet (`host`
# or `user@host`) or a directory. This is the one place to name it. Left
# empty, the machines on the tailnet are asked in turn and the first one
# that has the assets is used, so no machine's name has to be written here.
# DOTFILES_ASSET_SOURCE in the environment sets it for one run.
ASSET_SOURCE="${DOTFILES_ASSET_SOURCE:-}"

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

# Tailscale の auth key を 1Password に置く場合の項目 (install.sh が読む)。
# 無ければ従来どおり、表示される URL をブラウザで開いてログインする。
# 管理画面で Reusable な key を作り、password フィールドに入れておく。
OP_TAILSCALE_ITEM="${OP_TAILSCALE_ITEM:-dotfiles-tailscale-authkey}"
OP_TAILSCALE_FIELD="${OP_TAILSCALE_FIELD:-password}"

# Upstream of qylock-trial/repo, used when the asset source cannot be reached.
QYLOCK_URL=https://github.com/Darkkal44/qylock.git
QYLOCK_REV=c2933f27b655a999911e6699e1b2c67e59cbd428
