#!/bin/bash
here="$(cd "$(dirname "$0")/../bin" && pwd)"
export PKILL_GATE_REAL=/bin/echo
export KILLALL_GATE_REAL=/bin/echo
PKILL_GATE_LOG="$(mktemp)"
export PKILL_GATE_LOG
fail=0

expect() {
  local want="$1" cmd="$2"; shift 2
  "$here/$cmd" "$@" >/dev/null 2>&1
  local got=$?
  if [ "$want" = refuse ] && [ $got -ne 64 ]; then echo "FAIL expected refusal: $cmd $*"; fail=1
  elif [ "$want" = pass ] && [ $got -ne 0 ]; then echo "FAIL expected pass-through: $cmd $*"; fail=1
  else echo "ok   $want: $cmd $*"; fi
}

expect refuse pkill -f vite
expect refuse pkill -lf vite
expect refuse pkill -9lf vite
expect refuse pkill -f "vite/bin/vite.js" -n
expect refuse pkill -f cat
expect refuse pkill vite -n
expect refuse pkill -x node -9
expect pass pkill vite
expect pass pkill -9 vite
expect pass pkill -TERM vite
expect pass pkill -x node
expect pass pkill -n -x node
expect pass pkill -u "$USER" node
expect pass pkill -t ttys001 node
expect pass pkill -P 1 node
expect pass pkill -- -weird-name

expect refuse killall -m Helper
expect refuse killall -m .
expect refuse killall -vm cat
expect refuse killall -9 -m cat
expect refuse killall cat -m
expect refuse killall -u "$USER"
expect refuse killall -9 -u "$USER"
expect refuse killall -t ttys001
expect pass killall node
expect pass killall -9 node
expect pass killall -TERM node
expect pass killall -SIGALRM node
expect pass killall -emt node
expect pass killall -vtalrm node
expect pass killall node -9
expect pass killall -u "$USER" node
expect pass killall -c node
expect pass killall -s -m cat
expect pass killall -sm cat
expect pass killall -d -m cat
expect pass killall -s -u "$USER"
expect pass killall -l

if [ -s "$PKILL_GATE_LOG" ]; then echo "ok   refusals logged"; else echo "FAIL nothing logged"; fail=1; fi
rm -f "$PKILL_GATE_LOG"
exit $fail
