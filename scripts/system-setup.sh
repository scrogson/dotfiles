#!/usr/bin/env bash

# Machine setup beyond packages, for Omarchy. Every step checks first, so it is
# safe to run again; steps for software that isn't installed are skipped.
#
#   system-setup.sh [HOSTNAME]
#
# - Hostname (only when given), for the machine and its Tailscale node
# - SSH server with key-only login, trusting the GitHub account's public keys
# - Tailscale, with this user as operator so `tailscale set` needs no sudo
# - Rex server, started at boot
# - Claude's commit signing key, restored from 1Password, and allowed_signers

set -euo pipefail

GITHUB_USER="scrogson"
SIGNING_EMAILS="sonny@scrogg.in,sonny.scroggin@devo.com"
CLAUDE_KEY_REF="op://Private/claude_signing"

hostname_arg="${1:-}"

step() { printf '\n==> %s\n' "$*"; }
skip() { printf '    %s\n' "$*"; }

has() { command -v "$1" >/dev/null 2>&1; }

# --- Hostname ----------------------------------------------------------------

if [ -n "$hostname_arg" ]; then
  step "Hostname"
  if [ "$(hostnamectl hostname)" = "$hostname_arg" ]; then
    skip "already $hostname_arg"
  else
    sudo hostnamectl set-hostname "$hostname_arg"
    skip "set to $hostname_arg (open terminals show the old name until reopened)"
  fi
fi

# --- SSH server ----------------------------------------------------------------

step "SSH server (key-only login)"
if ! has sshd; then
  skip "openssh isn't installed, skipping"
else
  install -d -m 700 "$HOME/.ssh"
  touch "$HOME/.ssh/authorized_keys"
  chmod 600 "$HOME/.ssh/authorized_keys"

  if keys="$(curl -fsSL "https://github.com/$GITHUB_USER.keys")"; then
    added=0
    while read -r key; do
      [ -z "$key" ] && continue
      if ! grep -qF "$key" "$HOME/.ssh/authorized_keys"; then
        printf '%s\n' "$key" >>"$HOME/.ssh/authorized_keys"
        added=$((added + 1))
      fi
    done <<<"$keys"
    skip "authorized_keys: $added key(s) added from github.com/$GITHUB_USER.keys"
  else
    skip "couldn't fetch github.com/$GITHUB_USER.keys"
  fi

  # Turn off passwords only once a key can get in, or SSH locks everyone out.
  no_password=/etc/ssh/sshd_config.d/10-no-password.conf
  if [ ! -s "$HOME/.ssh/authorized_keys" ]; then
    skip "no authorized keys, so password login stays on"
  elif [ "$(cat "$no_password" 2>/dev/null)" != "PasswordAuthentication no" ]; then
    echo "PasswordAuthentication no" | sudo tee "$no_password" >/dev/null
    systemctl is-active -q sshd && sudo systemctl reload sshd
    skip "password login turned off"
  fi

  if systemctl is-enabled -q sshd && systemctl is-active -q sshd; then
    skip "sshd already enabled and running"
  else
    sudo systemctl enable --now sshd
  fi
fi

# --- Tailscale ---------------------------------------------------------------

step "Tailscale"
if ! has tailscale; then
  skip "tailscale isn't installed, skipping"
else
  if ! systemctl is-enabled -q tailscaled || ! systemctl is-active -q tailscaled; then
    sudo systemctl enable --now tailscaled
  fi

  if tailscale status >/dev/null 2>&1; then
    skip "already signed in"
  else
    # Prints a sign-in link and waits until you finish signing in.
    sudo tailscale up --operator="$USER"
  fi

  if [ -n "$hostname_arg" ]; then
    tailscale set --hostname="$hostname_arg" 2>/dev/null ||
      sudo tailscale set --hostname="$hostname_arg"
    skip "node name set to $hostname_arg"
  fi
fi

# --- Rex ---------------------------------------------------------------------

step "Rex server"
if ! has rex; then
  skip "rex isn't installed, skipping"
else
  rex server install
fi

# --- Claude signing key -------------------------------------------------------

step "Claude commit signing key"
key="$HOME/.ssh/claude_signing"
if [ -f "$key" ]; then
  skip "already at $key"
elif ! has op; then
  skip "1Password CLI isn't installed, skipping"
else
  # Approve the request in the 1Password app (Settings > Developer > CLI).
  if (umask 077 && op read "$CLAUDE_KEY_REF/private key?ssh-format=openssh" >"$key.tmp"); then
    mv "$key.tmp" "$key"
    ssh-keygen -y -f "$key" >"$key.pub"
    chmod 644 "$key.pub"
    skip "restored from 1Password"
  else
    rm -f "$key.tmp"
    skip "couldn't read $CLAUDE_KEY_REF (sign in with 'op signin'), skipping"
  fi
fi

# Trust your own signing key and Claude's for `git log --show-signature`.
if [ -f "$key.pub" ]; then
  allowed="$HOME/.ssh/allowed_signers"
  touch "$allowed"
  chmod 644 "$allowed"
  # Claude sessions point user.signingkey at a file through GIT_CONFIG_*, so
  # read your own key from the config file itself.
  own_key="$(env -u GIT_CONFIG_COUNT git config --global --get user.signingkey || true)"
  for pub in "$own_key" "$(cut -d' ' -f1-2 "$key.pub")"; do
    case "$pub" in ssh-*) ;; *) continue ;; esac
    grep -qF "$pub" "$allowed" || printf '%s %s\n' "$SIGNING_EMAILS" "$pub" >>"$allowed"
  done
  skip "allowed_signers lists both signing keys"
fi

printf '\n✓ System setup done\n'
