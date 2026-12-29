#!/usr/bin/env bash
# Build botpi on this machine (aarch64 via binfmt + the nixos-raspberrypi
# cache) and activate it on the Pi over SSH.
#   ./deploy.sh            switch now
#   ./deploy.sh boot       activate on next boot
#   ./deploy.sh test       activate without making it the boot default
# BOTPI_HOST overrides the target (default botpi.local, via avahi-resolve if NSS has no mDNS).
set -euo pipefail
cd "$(dirname "$0")"
action=${1:-switch}
host=${BOTPI_HOST:-}
if [ -z "$host" ]; then
  # the desktop's NSS has no mDNS, so ask avahi directly
  if getent hosts botpi.local >/dev/null; then
    host=botpi@botpi.local
  elif ip=$(avahi-resolve -4 -n botpi.local 2>/dev/null | cut -f2) && [ -n "$ip" ]; then
    host=botpi@$ip
  else
    echo "botpi.local not found; set BOTPI_HOST=botpi@<ip>" >&2
    exit 1
  fi
fi
echo "deploying to $host"
exec nixos-rebuild "$action" --flake .#botpi --target-host "$host" --sudo \
  --option accept-flake-config true
