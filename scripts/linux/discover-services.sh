#!/usr/bin/env bash
# Local snapshot only: no connections or configuration changes.
set -euo pipefail

if ! command -v ss >/dev/null 2>&1; then
  printf 'Missing ss (iproute2). No sockets were checked.\n' >&2
  exit 2
fi

printf 'Host: %s\n' "$(hostname)"
if [[ -r /etc/os-release ]]; then
  grep '^PRETTY_NAME=' /etc/os-release || true
fi
printf '\nTCP listeners and local UDP endpoints (current network namespace)\n'
if (( EUID != 0 )); then
  printf 'Visibility may be partial: process names can be hidden without elevated rights.\n'
fi
ss -lntup

if command -v systemctl >/dev/null 2>&1 && [[ -d /run/systemd/system ]]; then
  printf '\nRunning systemd services (may not have a listening port)\n'
  if ! systemctl list-units --type=service --state=running --no-legend --no-pager; then
    printf 'Systemd service inventory unavailable; socket results are still shown.\n' >&2
  fi
fi
