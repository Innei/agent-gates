#!/bin/bash
set -euo pipefail
dest="${1:-$HOME/.local/bin}"
mkdir -p "$dest"
for cmd in pkill killall; do
  install -m 755 "$(dirname "$0")/$cmd" "$dest/$cmd"
  echo "installed $dest/$cmd"
done

hash -r
for cmd in pkill killall; do
  found=$(command -v "$cmd")
  if [ "$found" != "$dest/$cmd" ]; then
    echo "warning: '$cmd' resolves to $found, not $dest/$cmd." >&2
    echo "put this line in ~/.zshenv so every zsh, interactive or not, sees it first:" >&2
    echo "  export PATH=\"$dest:\$PATH\"" >&2
    exit 1
  fi
done
echo "pkill and killall now resolve to the gate"
