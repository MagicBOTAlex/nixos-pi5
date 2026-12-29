#!/usr/bin/env bash
# Build botpi on this machine (aarch64 via binfmt + the nixos-raspberrypi
# cache) and activate it on the Pi over SSH.
#   ./deploy.sh            switch now
#   ./deploy.sh boot       activate on next boot
#   ./deploy.sh test       activate without making it the boot default
# BOTPI_HOST overrides the target (default botpi@botpi.local).
set -euo pipefail
cd "$(dirname "$0")"
action=${1:-switch}
host=${BOTPI_HOST:-botpi@botpi.local}
exec nixos-rebuild "$action" --flake .#botpi --target-host "$host" --sudo \
  --option accept-flake-config true
