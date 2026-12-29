#!/usr/bin/env bash
# Write the SD image (built here) to the SD card in botsnap's card reader,
# verify it by reading it back, then put the Wi-Fi secrets onto the card from
# botsnap's own NetworkManager profiles (the passphrases never leave botsnap).
#   ./flash-on-botsnap.sh [image]      default: result-sd/sd-image/*.img
# ERASES THE WHOLE CARD.
set -euo pipefail
cd "$(dirname "$0")"
img=${1:-$(echo result-sd/sd-image/*.img)}
snap=${SNAP_HOST:-botsnap}
# the USB SD reader on botsnap, by id so a renamed /dev/sdX cannot be hit
dev=/dev/disk/by-id/usb-Generic-_SD_MMC_MS_PRO_20121112761000000-0:0
ssh_() { ssh -o BatchMode=yes "$snap" "$@"; }
# GNU coreutils on botsnap (its PATH has toybox dd/head)
cu=$(ssh_ "nix build --no-link --print-out-paths nixpkgs#coreutils 2>/dev/null | tail -1")/bin
ssh_ "$cu/dd --version | grep -q GNU" || { echo "no GNU dd on $snap ($cu)" >&2; exit 1; }

[ -f "$img" ] || { echo "no image: $img" >&2; exit 1; }
size=$(stat -Lc %s "$img")
echo "image: $img ($((size / 1024 / 1024)) MiB)"

# refuse anything that is not a removable USB disk with room for the image
ssh_ "bash -s" <<EOF
set -euo pipefail
real=\$(readlink -f '$dev')
name=\${real#/dev/}
[ -b "\$real" ] || { echo "reader not found: $dev" >&2; exit 1; }
[ "\$(cat /sys/block/\$name/removable)" = 1 ] || { echo "\$real is not removable" >&2; exit 1; }
[ "\$(lsblk -dno TRAN "\$real")" = usb ] || { echo "\$real is not USB" >&2; exit 1; }
[ "\$(( \$(cat /sys/block/\$name/size) * 512 ))" -ge $size ] || { echo "card smaller than image" >&2; exit 1; }
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL "\$real"
for p in \$(lsblk -lno PATH "\$real"); do sudo umount "\$p" 2>/dev/null || true; done
EOF

echo "writing..."
zstd -T0 -3 -c "$img" | ssh_ "zstd -dc | sudo $cu/dd of='$dev' bs=4M iflag=fullblock oflag=direct conv=fsync status=progress"

echo "verifying..."
want=$(sha256sum "$img" | cut -d' ' -f1)
got=$(ssh_ "sudo $cu/head -c $size '$dev' | $cu/sha256sum | cut -d' ' -f1")
[ "$want" = "$got" ] || { echo "VERIFY FAILED: $want != $got" >&2; exit 1; }
echo "verified: $want"

echo "writing Wi-Fi secrets onto the card..."
ssh_ "bash -s" <<EOF
set -euo pipefail
sudo partprobe '$dev'; sudo udevadm settle
root=\$(readlink -f '$dev')2
m=\$(mktemp -d)
sudo mount "\$root" "\$m"
trap 'sudo umount "\$m"; rmdir "\$m"' EXIT
sudo install -d -m 700 "\$m/etc/botpi-secrets"
{
  printf 'psk_5g=%s\n' "\$(sudo nmcli -s -g 802-11-wireless-security.psk con show 'boostiest booster_5G')"
  printf 'psk_24=%s\n' "\$(sudo nmcli -s -g 802-11-wireless-security.psk con show 'boostiest booster')"
} | sudo install -m 600 /dev/stdin "\$m/etc/botpi-secrets/wifi.env"
# check without printing the passphrases
sudo awk -F= '{ print \$1 "=<" length(substr(\$0, index(\$0, "=") + 1)) " chars>" }' "\$m/etc/botpi-secrets/wifi.env"
sudo ls -la "\$m/etc/botpi-secrets"
sync
EOF
echo "done: put the card in the Pi; it should appear as botpi.local"
