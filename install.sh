#!/bin/bash
set -euo pipefail
dest="${1:-$HOME/.local/bin}"
mkdir -p "$dest"
install -m 755 "$(dirname "$0")/pkill" "$dest/pkill"
echo "installed $dest/pkill"

found=$(command -v pkill)
if [ "$found" != "$dest/pkill" ]; then
  echo "warning: 'pkill' resolves to $found, not $dest/pkill." >&2
  echo "put this line in ~/.zshenv so every zsh, interactive or not, sees it first:" >&2
  echo "  export PATH=\"$dest:\$PATH\"" >&2
  exit 1
fi
echo "pkill now resolves to the gate"
