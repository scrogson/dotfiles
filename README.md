# Dotfiles

<img max-width="1440" alt="screenshot" src="https://github.com/scrogson/dotfiles/assets/53274/fa256567-63c6-4f1e-86c4-66c1c6913589">

## Install

On a fresh machine — no clone needed, the script clones itself:

```sh
curl -fsSL https://raw.githubusercontent.com/scrogson/dotfiles/master/install.sh -o /tmp/dotfiles-install.sh && sh /tmp/dotfiles-install.sh
```

Downloading first rather than `curl | sh` keeps stdin a TTY, so Homebrew stays
interactive and `sudo`/`chsh` can prompt normally.

This installs Homebrew, runs `brew bundle`, links the dotfiles, syncs Neovim
plugins, loads the theme watcher, and switches the shell to fish.

The same script works on [Omarchy](https://omarchy.org) (Arch). There it
installs the packages in `Pacfile` with `yay`, backs up Omarchy's own
nvim/git/lazygit/starship configs to `~/.dotfiles-backup/`, installs an Omarchy
`theme-set` hook instead of the launchd watcher (light/dark follows the Omarchy
theme), and makes WezTerm the default terminal.

Afterwards, swap the remote to SSH so you can push:

```sh
git -C ~/.dotfiles remote set-url origin git@github.com:scrogson/dotfiles
```

## Common tasks

```sh
just link            # re-link dotfiles (rcup + lazygit/bat extras)
just theme-watcher   # install/reload the light-dark theme launch agent
just omarchy         # Omarchy: bar widget, bar layout, YubiKey-aware lock screen
just yubikey         # Omarchy: YubiKey for sudo, polkit and the lock screen
just ultrafine       # Omarchy: brightness keys for the LG UltraFine
just luks-kvm        # Omarchy on Apple Silicon: Thunderbolt monitor/keyboard at the LUKS prompt
just system [name]   # Omarchy: SSH key-only login, Tailscale, Rex, Claude's signing key
just packages        # Omarchy: installed packages missing from the Pacfile, and the reverse
```

### Claude servers (Linux only)

`claude-serve FOLDER NAME [SESSIONS]` keeps a `claude remote-control` server
running in FOLDER, restarting it 15 seconds after it stops. Every server runs
in `claude.slice`, which caps all of them together at 70% of RAM and 2G of
swap. To start one, open a Rex session with `rex new dotfiles`, go to the
project folder, then run:

```sh
claude-serve . dotfiles 3
```

See [THEME_SWITCHING.md](THEME_SWITCHING.md) for how automatic light/dark
switching works, and [wezterm.md](wezterm.md) for the terminal setup.

### macOS system settings

`scripts/macos/` captures user-level macOS preferences on the old Mac and
re-applies them on the new one — see its [README](scripts/macos/README.md).
