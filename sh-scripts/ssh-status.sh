#!/usr/bin/env bash
# shellcheck disable=SC2016 # single-quoted ${color...} is literal conky markup
set -euo pipefail

# Prints a conky segment listing the SSH keys loaded in ssh-agent,
# each shown as the first $LEN characters of its SHA256 fingerprint
# (the same fingerprint ssh-add -l and GitHub's SSH keys page show).

LEN=3

fps=$(keychain --quiet list --json 2>/dev/null | jq -r '.[] | "\(.type) \(.key)"' 2>/dev/null |
  ssh-keygen -lf - 2>/dev/null |
  awk -v n="$LEN" '{ sub(/^SHA256:/, "", $2); print substr($2, 1, n) }' || true)

if [[ -n $fps ]]; then
  echo '${color bbb}SSH: ${color7}'"$(paste -sd' ' <<<"$fps")"
else
  echo '${color bbb}SSH: ${color0}none'
fi
