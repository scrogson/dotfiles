#!/usr/bin/env bash

# Adds the third-party pacman repositories the Pacfile installs from, so
# install.sh can install their packages with the rest. Safe to run again: a
# repository pacman already knows, or a key it already trusts, is left alone.
#
# Each key is checked against the fingerprint pinned here before pacman trusts
# it, so a key that changes upstream stops the install instead of being trusted.
#
#   name       pacman section, and /etc/pacman.d/<name>.conf
#   key        URL of the OpenPGP key that signs the packages and database
#   fpr        that key's full primary fingerprint
#   server     the repository's Server line (keep the literal $arch)

set -euo pipefail

repos=(
  # Rex, the terminal multiplexer (rex, rex-keyring).
  # https://www.superlogical.com/rex/docs/linux/installation
  'rex|https://pkgs.superlogical.com/rex/keys/rex.asc|E28636AC71905C6DDE40C1EDFAA6B80F641307A7|https://pkgs.superlogical.com/rex/arch/stable/$arch'
  # Rex Rune, an unofficial native Rex client (rex-rune-bin).
  # https://github.com/shuv1337/rex-rune/blob/main/docs/install.md
  'rex-linux|https://pkg.shuv.dev/rex-linux-archive-key.asc|4BC4B85F4AF37FA0D834B0B52B192F3817340BAB|https://pkg.shuv.dev/arch/$arch'
)

say() { printf '    %s\n' "$*"; }

added=()

for repo in "${repos[@]}"; do
  IFS='|' read -r name key fpr server <<<"$repo"

  # pacman trusts a key once it is in its keyring and signed by the local
  # master key. A full-trust uid on the key means that's already done.
  if pacman-key --list-keys "$fpr" 2>/dev/null | grep -q '^uid *\[ *full *\]'; then
    say "$name: key $fpr already trusted"
  else
    tmp="$(mktemp -d)"
    curl --proto '=https' --tlsv1.2 -fsSL "$key" -o "$tmp/key.asc"
    got="$(gpg --homedir "$tmp" --show-keys --with-colons "$tmp/key.asc" 2>/dev/null |
      awk -F: '$1 == "pub" { want = ($2 != "r") } $1 == "fpr" && want { print $10; want = 0 }')"
    if ! grep -qxF "$fpr" <<<"$got"; then
      rm -rf "$tmp"
      echo "$name: $key has fingerprint(s) $got, expected $fpr; not trusting it" >&2
      exit 1
    fi
    sudo pacman-key --init
    sudo pacman-key --add "$tmp/key.asc"
    sudo pacman-key --lsign-key "$fpr"
    rm -rf "$tmp"
    say "$name: key $fpr trusted"
  fi

  if pacman-conf --repo-list | grep -qxF "$name"; then
    say "$name: repository already configured"
  else
    printf '[%s]\nSigLevel = Required DatabaseRequired\nServer = %s\n' "$name" "$server" |
      sudo tee "/etc/pacman.d/$name.conf" >/dev/null
    printf '\nInclude = /etc/pacman.d/%s.conf\n' "$name" | sudo tee -a /etc/pacman.conf >/dev/null
    say "$name: repository added"
  fi

  added+=("$name")
done

# Download these repositories' package lists only. Omarchy upgrades the system
# through `omarchy update`, so a plain pacman -Sy here would leave it half
# upgraded. A config holding just [options] and these sections refreshes them
# alone; pacman keeps one copy of each list, which the real config then reads.
only="$(mktemp)"
trap 'rm -f "$only"' EXIT
pacman-conf | awk '/^\[/ { keep = ($0 == "[options]") } keep' >"$only"
for name in "${added[@]}"; do
  pacman-conf --repo="$name" | sed "1i [$name]" >>"$only"
done
sudo pacman -Sy --config "$only"
