#!/usr/bin/env bash
# secrets.sh — the encrypted secrets in nixos/secrets/ and the key that
# opens them.
#
# The secrets (listed in nixos/secrets/manifest.nix) are in git, encrypted
# to one age key. That key is kept in 1Password and nowhere in the repo;
# each machine gets a copy at SOPS_KEY_FILE, readable by root only, and the
# NixOS configuration decrypts and places the secrets when it is activated.
#
# Usage:
#   ./secrets.sh unlock              # 1Password -> SOPS_KEY_FILE (asks to sign in)
#   ./secrets.sh unlock <key-file>   # the same from a file holding the key
#   ./secrets.sh register <key-file> # save the key in 1Password (once, by the owner)
#   ./secrets.sh opfield <item> [field] # read one field from 1Password
#   ./secrets.sh capture             # re-encrypt this machine's files into SOPS_FILE
#   ./secrets.sh check [<dir>]       # decrypt into <dir> and compare with this machine
#   ./secrets.sh list                # names and destinations
#
# The 1Password item, the key location and the files are set in targets.sh
# and can be overridden from the environment (SOPS_OP_VAULT, SOPS_KEY_FILE,
# SOPS_FILE, ...), which is how a test runs this with a throwaway key.
set -euo pipefail
cd "$(dirname "$0")"
REPO="$(pwd)"
source ./targets.sh

export NIX_CONFIG="${NIX_CONFIG:-experimental-features = nix-command flakes}"$'\n'"warn-dirty = false"
# The vault is optional: left empty, 1Password uses the account's own default
# vault (its name differs by account type and language), and the item is
# found by its title.
OP_VAULT_ARGS=()
[ -z "$SOPS_OP_VAULT" ] || OP_VAULT_ARGS=(--vault "$SOPS_OP_VAULT")
OP_REF="1Password item '$SOPS_OP_ITEM' (field $SOPS_OP_FIELD${SOPS_OP_VAULT:+, vault $SOPS_OP_VAULT})"

# Print the key held in 1Password.
op_key() {
  "$OP" item get "$SOPS_OP_ITEM" "${OP_VAULT_ARGS[@]}" \
    --fields "label=$SOPS_OP_FIELD" --reveal
}

die() { echo "secrets: $*" >&2; exit 1; }

# age, sops and jq at the versions the system is built from.
tool() {
  local out
  out="$(nix build --no-link --print-out-paths --inputs-from "$REPO/nixos" \
    "nixpkgs#$1" | grep -v -- '-man$' | head -1)" || die "could not get $1"
  echo "$out/bin/${2:-$1}"
}
# 1Password CLI is unfree, so it is only fetched here, when needed.
op_tool() {
  if command -v op >/dev/null; then command -v op; return; fi
  local out
  out="$(NIXPKGS_ALLOW_UNFREE=1 nix build --impure --no-link --print-out-paths \
    --inputs-from "$REPO/nixos" 'nixpkgs#_1password-cli' | head -1)" ||
    die "could not get the 1Password CLI"
  echo "$out/bin/op"
}

# A private directory in memory, removed when the script ends.
WORK=""
workdir() {
  [ -n "$WORK" ] && return
  local base="${XDG_RUNTIME_DIR:-/dev/shm}"
  [ -d "$base" ] && [ -w "$base" ] || base="${TMPDIR:-/tmp}"
  WORK="$(umask 077; mktemp -d "$base/secrets.XXXXXX")"
  trap 'rm -rf "$WORK"' EXIT
}

# The age public key the secrets file is encrypted to.
recipient() {
  [ -r "$SOPS_FILE" ] || die "no secrets file at $SOPS_FILE"
  sed -n 's/^[[:space:]]*-\{0,1\}[[:space:]]*recipient:[[:space:]]*\(age1[a-z0-9]*\).*/\1/p' \
    "$SOPS_FILE" | head -1
}

# Sign in to 1Password. Uses the session there already is (desktop app
# integration, service account); otherwise adds the account for this run
# only, in a configuration directory that is removed afterwards.
# A caller that sets OP_CONFIG_DIR keeps the session across invocations
# (install.sh does this to read the age key and the Tailscale auth key with
# one sign-in).
OP=""
op_config_owned=0
op_signin() {
  OP="$(op_tool)"
  if "$OP" whoami >/dev/null 2>&1; then return; fi
  [ -t 0 ] || die "1Password sign-in needs a terminal"
  if [ -z "${OP_CONFIG_DIR:-}" ]; then
    workdir
    export OP_CONFIG_DIR="$WORK/op"
    op_config_owned=1
  fi
  mkdir -p -m 700 "$OP_CONFIG_DIR"; chmod 700 "$OP_CONFIG_DIR"
  echo "Sign in to 1Password (sign-in address, email, Secret Key, password):" >&2
  eval "$("$OP" account add --signin)" || die "1Password sign-in failed"
  "$OP" whoami >/dev/null 2>&1 || die "1Password sign-in failed"
}

# Print the secret key line of an age key file, without the comments.
key_line() { grep -m1 '^AGE-SECRET-KEY-' "$1" || true; }

# Run as root unless the key location is this user's (a test directory).
as_root() {
  local d; d="$(dirname "$SOPS_KEY_FILE")"
  while [ ! -e "$d" ]; do d="$(dirname "$d")"; done
  if [ -w "$d" ]; then "$@"; else sudo "$@"; fi
}

cmd_unlock() {
  local from="${1:-}" age_keygen want got
  age_keygen="$(tool age age-keygen)"
  want="$(recipient)"
  [ -n "$want" ] || die "$SOPS_FILE names no age recipient"

  if as_root test -s "$SOPS_KEY_FILE" &&
      [ "$(as_root cat "$SOPS_KEY_FILE" | "$age_keygen" -y 2>/dev/null)" = "$want" ]; then
    echo "key already installed at $SOPS_KEY_FILE"
    return
  fi

  workdir
  if [ -n "$from" ]; then
    [ -r "$from" ] || die "cannot read $from"
    key_line "$from" > "$WORK/key.txt"
  else
    op_signin
    echo "reading $OP_REF" >&2
    op_key 2>"$WORK/op.err" | tr -d '\r' > "$WORK/read.txt" || {
      sed 's/^/  /' "$WORK/op.err" >&2
      die "could not read $OP_REF
       check the item name ('op item list') and set SOPS_OP_ITEM /
       SOPS_OP_FIELD / SOPS_OP_VAULT in targets.sh"
    }
    key_line "$WORK/read.txt" > "$WORK/key.txt"
    if [ "$op_config_owned" = 1 ]; then
      "$OP" signout >/dev/null 2>&1 || true
    fi
  fi

  [ -s "$WORK/key.txt" ] || die "that is not an age key (no AGE-SECRET-KEY- line)"
  got="$("$age_keygen" -y "$WORK/key.txt" 2>/dev/null)" || die "that is not a valid age key"
  [ "$got" = "$want" ] || die "that key does not open $SOPS_FILE
       (it is $got, the file is encrypted to $want)"

  as_root install -D -m 600 "$WORK/key.txt" "$SOPS_KEY_FILE"
  echo "installed the key at $SOPS_KEY_FILE"
}

# Read one field of a 1Password item. install.sh uses this for the Tailscale
# auth key (and keeps its 1Password session in OP_CONFIG_DIR so that this and
# `unlock` share one sign-in).
cmd_opfield() {
  local item="${1:-}" field="${2:-$SOPS_OP_FIELD}"
  [ -n "$item" ] || die "usage: $0 opfield <item> [field]"
  op_signin
  "$OP" item get "$item" "${OP_VAULT_ARGS[@]}" \
    --fields "label=$field" --reveal | tr -d '\r'
}

cmd_register() {
  local from="${1:-}" age_keygen jq want got
  [ -n "$from" ] && [ -r "$from" ] || die "usage: $0 register <key-file>"
  age_keygen="$(tool age age-keygen)"; jq="$(tool jq)"
  want="$(recipient)"
  workdir
  key_line "$from" | tr -d '\n' > "$WORK/key.txt"
  got="$("$age_keygen" -y "$WORK/key.txt" 2>/dev/null)" || die "$from is not an age key"
  [ "$got" = "$want" ] || die "$from does not open $SOPS_FILE"

  op_signin
  if op_key >"$WORK/have.txt" 2>/dev/null; then
    [ "$("$age_keygen" -y "$WORK/have.txt" 2>/dev/null)" = "$want" ] &&
      { echo "already in 1Password: $OP_REF"; return; }
    die "$OP_REF exists and holds something else; rename or remove that item first"
  fi

  # The key goes in as an item template, never as an argument. If saving
  # fails, stay signed in and ask where to save instead of starting over.
  "$jq" -n --rawfile key "$WORK/key.txt" --arg title "$SOPS_OP_ITEM" --arg field "$SOPS_OP_FIELD" '{
      title: $title, category: "PASSWORD",
      fields: [
        { id: $field, type: "CONCEALED", purpose: "PASSWORD", label: $field, value: $key },
        { id: "notesPlain", type: "STRING", purpose: "NOTES", label: "notesPlain",
          value: "age key for the sops secrets in the dotfiles repository (nixos/secrets). Read by ./secrets.sh unlock." }
      ] }' > "$WORK/item.json"
  local vault
  until "$OP" item create "${OP_VAULT_ARGS[@]}" --template "$WORK/item.json" >/dev/null 2>"$WORK/op.err"; do
    sed 's/^/  /' "$WORK/op.err" >&2
    echo "could not save the item${SOPS_OP_VAULT:+ in vault '$SOPS_OP_VAULT'}. Vaults in this account:" >&2
    "$OP" vault list >&2 || true
    read -r -p "vault to save in (name or ID; empty to give up): " vault || vault=""
    [ -n "$vault" ] || die "not saved"
    SOPS_OP_VAULT="$vault"; OP_VAULT_ARGS=(--vault "$vault")
  done

  # Read it back the way a new machine will.
  op_key > "$WORK/have.txt" || die "saved, but $OP_REF cannot be read back"
  [ "$("$age_keygen" -y "$WORK/have.txt" 2>/dev/null)" = "$want" ] ||
    die "saved, but what $OP_REF returns is not the key"
  echo "saved and read back: $OP_REF"
}

# name<TAB>home<TAB>seed<TAB>command, one secret per line.
manifest() {
  local jq; jq="$(tool jq)"
  nix eval --json --file "$SOPS_MANIFEST" |
    "$jq" -r 'to_entries[] | [.key, (.value.home // "-"), (.value.seed // false | tostring),
      (.value.command // "-")] | @tsv'
}

cmd_list() {
  local name home seed command
  while IFS=$'\t' read -r name home seed command; do
    if [ "$home" = - ]; then printf '%-20s /run/secrets/%s  (from: %s)\n' "$name" "$name" "$command"
    elif [ "$seed" = true ]; then printf '%-20s ~/%s  (copied once)\n' "$name" "$home"
    else printf '%-20s ~/%s\n' "$name" "$home"; fi
  done < <(manifest)
}

cmd_capture() {
  local sops jq name home seed command args=() to
  sops="$(tool sops)"; jq="$(tool jq)"
  workdir
  while IFS=$'\t' read -r name home seed command; do
    if [ "$home" != - ]; then
      [ -r "$HOME/$home" ] || die "$name: ~/$home is not on this machine"
      cat -- "$HOME/$home" > "$WORK/$name"
    else
      # A command's output is one value: no trailing newline.
      bash -c "$command" > "$WORK/$name.out" || die "$name: '$command' failed"
      printf '%s' "$(cat "$WORK/$name.out")" > "$WORK/$name"
      rm -f "$WORK/$name.out"
      [ -s "$WORK/$name" ] || die "$name: '$command' printed nothing"
    fi
    args+=(--rawfile "$name" "$WORK/$name")
  done < <(manifest)

  # The recipient comes from .sops.yaml; SOPS_RECIPIENT replaces it (tests).
  to=()
  [ -z "${SOPS_RECIPIENT:-}" ] || to=(--config /dev/null encrypt --age "$SOPS_RECIPIENT")
  [ ${#to[@]} -gt 0 ] || to=(encrypt)
  "$jq" -n "${args[@]}" '$ARGS.named' |
    "$sops" "${to[@]}" --filename-override "$SOPS_FILE" \
      --input-type json --output-type yaml /dev/stdin > "$WORK/out.yaml" ||
    die "encryption failed; $SOPS_FILE is unchanged"
  cat "$WORK/out.yaml" > "$SOPS_FILE"
  echo "encrypted $(( ${#args[@]} / 3 )) secrets into $SOPS_FILE"
}

cmd_check() {
  local dir="${1:-}" sops name home seed command out rc=0
  sops="$(tool sops)"
  workdir
  [ -n "$dir" ] || dir="$WORK/check"
  mkdir -p "$dir"; chmod 700 "$dir"
  if [ -z "${SOPS_AGE_KEY_FILE:-}" ] && [ -z "${SOPS_AGE_KEY:-}" ]; then
    if [ -r "$SOPS_KEY_FILE" ]; then export SOPS_AGE_KEY_FILE="$SOPS_KEY_FILE"
    else SOPS_AGE_KEY="$(sudo cat "$SOPS_KEY_FILE")" || die "no key: run $0 unlock"
      export SOPS_AGE_KEY; fi
  fi
  while IFS=$'\t' read -r name home seed command; do
    out="$dir/$([ "$home" = - ] && echo "$name" || echo "$home")"
    mkdir -p "$(dirname "$out")"
    ( umask 077; "$sops" decrypt --extract "[\"$name\"]" "$SOPS_FILE" > "$out" ) ||
      { echo "FAILED   $name"; rc=1; continue; }
    if [ "$home" = - ]; then echo "decrypted $name ($(wc -c < "$out") bytes)"
    elif [ ! -e "$HOME/$home" ]; then echo "new       ~/$home"
    elif cmp -s "$out" "$HOME/$home"; then echo "same      ~/$home"
    elif [ "$seed" = true ]; then echo "differs   ~/$home (copied once, so expected to drift)"
    else echo "DIFFERS   ~/$home"; rc=1; fi
  done < <(manifest)
  return "$rc"
}

case "${1:-}" in
  unlock)   shift; cmd_unlock "$@" ;;
  opfield)  shift; cmd_opfield "$@" ;;
  register) shift; cmd_register "$@" ;;
  capture)  cmd_capture ;;
  check)    shift; cmd_check "$@" ;;
  list)     cmd_list ;;
  *) sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 1 ;;
esac
