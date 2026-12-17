#!/bin/bash
# Lets the brightness keys set the LG UltraFine's brightness over its USB
# controls (see tag-linux/local/bin/ultrafine-brightness): installs a udev
# rule giving the logged-in user access to that monitor's controls only.
#
# Safe to re-run.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
rule=70-lg-ultrafine-brightness.rules

echo "==> Installing /etc/udev/rules.d/$rule"
sudo install -m 0644 "$here/$rule" "/etc/udev/rules.d/$rule"
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=hidraw --action=change
echo "✓ UltraFine brightness keys ready"
