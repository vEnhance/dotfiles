#!/bin/bash

# Upgrade the tools that installers/ only install-if-missing.

set -euo pipefail
# shellcheck source=installers/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/installers/lib.sh"

echo -e "${BOLD_MAG}==>${RESET} uv tools"
if command -v uv >/dev/null; then
  uv tool upgrade --all
else
  warn "uv not found, not upgrading uv tools"
fi
