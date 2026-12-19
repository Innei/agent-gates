#!/bin/bash
here="$(cd "$(dirname "$0")" && pwd)"
export PKILL_GATE_REAL=/bin/echo
PKILL_GATE_LOG="$(mktemp)"
export PKILL_GATE_LOG
fail=0

expect() {
  local want="$1"; shift
  "$here/pkill" "$@" >/dev/null 2>&1
  local got=$?
  if [ "$want" = refuse ] && [ $got -ne 64 ]; then echo "FAIL expected refusal: pkill $*"; fail=1
  elif [ "$want" = pass ] && [ $got -ne 0 ]; then echo "FAIL expected pass-through: pkill $*"; fail=1
  else echo "ok   $want: pkill $*"; fi
}

expect refuse -f vite
expect refuse -lf vite
expect refuse -9lf vite
expect refuse -f "vite/bin/vite.js" -n
expect refuse vite -n
expect refuse -x node -9
expect pass vite
expect pass -9 vite
expect pass -TERM vite
expect pass -x node
expect pass -n -x node
expect pass -u "$USER" node
expect pass -t ttys001 node
expect pass -P 1 node
expect pass -- -weird-name

if [ -s "$PKILL_GATE_LOG" ]; then echo "ok   refusals logged"; else echo "FAIL nothing logged"; fail=1; fi
rm -f "$PKILL_GATE_LOG"
exit $fail
