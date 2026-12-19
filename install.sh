#!/bin/bash
set -euo pipefail
dest="${1:-$HOME/.local/bin}"
mkdir -p "$dest"
here="$(cd "$(dirname "$0")" && pwd)"
cmds=()
for f in "$here"/bin/*; do cmds+=("${f##*/}"); done
for cmd in "${cmds[@]}"; do
  install -m 755 "$here/bin/$cmd" "$dest/$cmd"
  echo "installed $dest/$cmd"
done

hash -r
missing=0
for cmd in "${cmds[@]}"; do
  first=$(type -ap "$cmd" | grep -v '/\.claude/rm-guard/' | head -1 || true)
  if [ "$first" != "$dest/$cmd" ]; then
    echo "warning: '$cmd' resolves to ${first:-nothing}, not $dest/$cmd." >&2
    echo "put this line in ~/.zshenv so every zsh, interactive or not, sees it first:" >&2
    echo "  export PATH=\"$dest:\$PATH\"" >&2
    missing=1
  fi
done
[ "$missing" = 0 ] || exit 1
echo "${cmds[*]} now resolve to the gates"
