#!/usr/bin/env bash

# Compares installed packages with the Pacfile, so the Pacfile stays the list of
# everything a new Omarchy machine needs. Packages Omarchy installs itself (its
# package lists and the omarchy package's dependencies) and anything matching
# Pacfile.ignore are left out. Exits 1 when the two differ.

set -euo pipefail

DOTFILES="${DOTFILES:-$HOME/.dotfiles}"

# Strips comments and blank lines from a one-entry-per-line file.
entries() {
  sed -e 's/#.*//' "$@" | tr -s ' \t' '\n' | grep . | sort -u
}

pacfile="$(entries "$DOTFILES/Pacfile")"
if [ "$(uname -m)" != "x86_64" ]; then
  pacfile="$(grep -v 'x86_64-only' "$DOTFILES/Pacfile" | entries)"
fi

omarchy="$(
  {
    entries /usr/share/omarchy/install/*.packages 2>/dev/null || true
    pactree -u -d1 omarchy 2>/dev/null || true
  } | sort -u
)"

ignored=()
if [ -f "$DOTFILES/Pacfile.ignore" ]; then
  mapfile -t ignored < <(entries "$DOTFILES/Pacfile.ignore")
fi

is_ignored() {
  local pattern
  for pattern in "${ignored[@]}"; do
    # shellcheck disable=SC2053 # the pattern is a glob on purpose
    [[ "$1" == $pattern ]] && return 0
  done
  return 1
}

# A Pacfile entry can be met by a package that provides it, as rustup provides
# rust-analyzer.
provides_pacfile_entry() {
  local provided
  for provided in $(pacman -Qi "$1" | sed -n 's/^Provides *: //p'); do
    grep -qxF "${provided%%[<>=]*}" <<<"$pacfile" && return 0
  done
  return 1
}

extra=()
while read -r pkg; do
  is_ignored "$pkg" || provides_pacfile_entry "$pkg" || extra+=("$pkg")
done < <(comm -23 <(pacman -Qqe | sort -u) <(sort -u <<<"$pacfile"$'\n'"$omarchy"))

missing=()
while read -r pkg; do
  pacman -Q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done <<<"$pacfile"

status=0

if [ ${#extra[@]} -gt 0 ]; then
  status=1
  echo "Installed but not in the Pacfile (add them, or to Pacfile.ignore):"
  for pkg in "${extra[@]}"; do
    required_by="$(pacman -Qi "$pkg" | sed -n 's/^Required By *: //p')"
    if [ "$required_by" != "None" ]; then
      printf '  %-28s (needed by %s)\n' "$pkg" "$required_by"
    else
      printf '  %s\n' "$pkg"
    fi
  done
fi

if [ ${#missing[@]} -gt 0 ]; then
  status=1
  [ ${#extra[@]} -gt 0 ] && echo
  echo "In the Pacfile but not installed (run install.sh, or drop them):"
  printf '  %s\n' "${missing[@]}"
fi

if [ $status -eq 0 ]; then
  echo "✓ Installed packages match the Pacfile"
fi

exit $status
