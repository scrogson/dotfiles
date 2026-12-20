# Symlink dotfiles
link: _link-os
    ./scripts/git-theme.sh
    ./scripts/git-os.sh
    @echo "✓ Dotfiles linked successfully"

[macos]
_link-os:
    env RCRC=$HOME/.dotfiles/rcrc rcup
    mkdir -p ~/Library/Application\ Support/lazygit
    ln -sf ~/.dotfiles/config/lazygit/config.yml ~/Library/Application\ Support/lazygit/config.yml
    mkdir -p ~/.config/bat
    ln -sf ~/.dotfiles/config/bat/themes ~/.config/bat/themes
    bat cache --build

# rcup -f: Omarchy ships its own nvim/git/lazygit/starship configs; install.sh
# backs those up first. rcup links config/bat/themes on its own here.
[linux]
_link-os:
    env RCRC=$HOME/.dotfiles/rcrc rcup -f
    bat cache --build

# Install and load the macOS theme watcher launch agent
[macos]
theme-watcher:
    mkdir -p ~/Library/LaunchAgents
    ln -sf ~/.dotfiles/config/launchd/com.user.theme-watcher.plist ~/Library/LaunchAgents/com.user.theme-watcher.plist
    -launchctl bootout gui/$(id -u)/com.user.theme-watcher 2>/dev/null
    launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.user.theme-watcher.plist
    @echo "✓ Theme watcher loaded"

# Omarchy has no appearance to poll — it runs theme-set hooks on every theme
# switch, after updating the color-scheme preference theme-mode.sh reads.
[linux]
theme-watcher:
    mkdir -p ~/.config/omarchy/hooks/theme-set.d
    ln -sf ~/.dotfiles/config/omarchy/hooks/theme-set.d/dotfiles-themes ~/.config/omarchy/hooks/theme-set.d/dotfiles-themes
    ./scripts/update-themes.sh
    @echo "✓ Omarchy theme-set hook installed"

# Omarchy shell extras. The bar widgets are linked; shell.json, shell.toml,
# the default agent/dictation picks and the lock screen plugin are copied,
# because Omarchy saves those by renaming a new file over them (which would
# replace a link) and the lock should be a real folder.
# The repo copies are snapshots: copy changes back after editing them live.
#
# Install Omarchy bar widgets, shell settings, default apps and lock screen
[linux]
omarchy:
    mkdir -p ~/.config/omarchy/bar/modules ~/.config/omarchy/plugins
    ln -sf ~/.dotfiles/config/omarchy/bar/modules/sysstats.qml ~/.config/omarchy/bar/modules/sysstats.qml
    ln -sf ~/.dotfiles/config/omarchy/bar/modules/zulu.qml ~/.config/omarchy/bar/modules/zulu.qml
    cp -b ~/.dotfiles/config/omarchy/shell.json ~/.config/omarchy/shell.json
    cp -b ~/.dotfiles/config/omarchy/shell.toml ~/.config/omarchy/shell.toml
    mkdir -p ~/.config/omarchy/defaults
    cp -b ~/.dotfiles/config/omarchy/defaults/agent ~/.dotfiles/config/omarchy/defaults/dictation ~/.config/omarchy/defaults/
    # owe (wallpaper daemon) ships its theme-set hook; link it when owe is installed.
    if pacman -Q owe >/dev/null 2>&1; then mkdir -p ~/.config/omarchy/hooks/theme-set.d && ln -sf /usr/share/owe/10-owe-sync ~/.config/omarchy/hooks/theme-set.d/10-owe-sync; fi
    cp -rT ~/.dotfiles/config/omarchy/plugins/scrogson.lock ~/.config/omarchy/plugins/scrogson.lock
    omarchy restart shell
    @echo "✓ Omarchy bar widgets, shell settings, defaults and lock screen installed"

# List packages installed but missing from the Pacfile, and the reverse
[linux]
packages:
    ./scripts/package-drift.sh

# A hostname, if given, also renames the machine and its Tailscale node.
#
# Set up SSH key-only login, Tailscale, Rex and Claude's signing key
[linux]
system hostname="":
    ./scripts/system-setup.sh {{hostname}}

# YubiKey for sudo, polkit dialogs and the lock screen (password stays as fallback)
[linux]
yubikey:
    ./system/yubikey/setup.sh

# Brightness keys for the LG UltraFine (udev rule for its USB controls)
[linux]
ultrafine:
    ./system/ultrafine/setup.sh

# Apple Silicon: Thunderbolt monitor, keyboard and mouse at the LUKS prompt
[linux]
luks-kvm:
    ./system/luks-kvm/setup.sh

# Remap Caps Lock to Control via a launch agent (survives reboot)
[macos]
caps-to-control:
    mkdir -p ~/Library/LaunchAgents
    ln -sf ~/.dotfiles/config/launchd/com.user.caps-to-control.plist ~/Library/LaunchAgents/com.user.caps-to-control.plist
    -launchctl bootout gui/$(id -u)/com.user.caps-to-control 2>/dev/null
    launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.user.caps-to-control.plist
    @echo "✓ Caps Lock remapped to Control"

# Back up ~/.claude to an external volume (default: ENIGMA)
backup-claude volume="/Volumes/ENIGMA":
    ~/.dotfiles/scripts/backup-claude.sh {{volume}}

# Restore ~/.claude from an external volume (default: ENIGMA)
restore-claude volume="/Volumes/ENIGMA":
    ~/.dotfiles/scripts/restore-claude.sh {{volume}}
