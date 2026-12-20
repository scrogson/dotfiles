#!/bin/bash
# Makes a Thunderbolt monitor (and the keyboard/mouse plugged into it) work at
# the LUKS passphrase prompt on an Apple Silicon Mac running Omarchy:
#
# - 96-dwc3-apple.conf puts the USB-C ports' controller driver in the initramfs
# - 90-thunderbolt-early-auth.rules authorizes known monitors before unlock,
#   and 96-thunderbolt-early-auth.conf bundles that rule into the initramfs
#
# Then rebuilds the boot image. Safe to re-run; does nothing on other machines.
# Background: https://gist.github.com/scrogson/f024aebd05bc0009ee95b07a218fb8db
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)

if ! tr '\0' '\n' </sys/firmware/devicetree/base/compatible 2>/dev/null | grep -qx 'apple,arm-platform'; then
  echo "• not an Apple Silicon Mac; nothing to do"
  exit 0
fi

echo "==> Installing mkinitcpio drop-ins and udev rule"
sudo install -m 0644 "$here/96-dwc3-apple.conf" /etc/mkinitcpio.conf.d/96-dwc3-apple.conf
sudo install -m 0644 "$here/96-thunderbolt-early-auth.conf" /etc/mkinitcpio.conf.d/96-thunderbolt-early-auth.conf
sudo install -m 0644 "$here/90-thunderbolt-early-auth.rules" /etc/udev/rules.d/90-thunderbolt-early-auth.rules
udevadm verify /etc/udev/rules.d/90-thunderbolt-early-auth.rules

# Warn about connected Thunderbolt devices the rule doesn't cover yet.
for dev in /sys/bus/thunderbolt/devices/*; do
  [[ -f $dev/unique_id && -f $dev/device_name ]] || continue
  [[ $(basename "$dev") == *-0 ]] && continue   # the Mac itself
  uuid=$(cat "$dev/unique_id")
  grep -q "$uuid" "$here/90-thunderbolt-early-auth.rules" ||
    echo "• $(cat "$dev/vendor_name" 2>/dev/null) $(cat "$dev/device_name") ($uuid) isn't in the rule; add it to $here/90-thunderbolt-early-auth.rules to use it at the LUKS prompt"
done

echo "==> Rebuilding the boot image"
sudo limine-mkinitcpio
echo "✓ Thunderbolt monitor ready for the LUKS prompt; reboot to test"
