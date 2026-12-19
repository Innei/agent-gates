#!/bin/bash
here="$(cd "$(dirname "$0")" && pwd)"
gate="$here/../bin/rm"
sandbox="$(mktemp -d)"
H="$sandbox/home"
export HOME="$H"
export RM_GATE_REAL=/bin/echo
export RM_GATE_LOG="$sandbox/rm-gate.log"
export RM_GATE_CONFIG="$sandbox/protected"
fail=0

mkdir -p "$H/git/org/repo/.git" "$H/git/org/repo/src" "$H/git/org/repo/dist" "$H/git/org/repo/node_modules" \
  "$H/git/org/worktree" "$H/Library/Application Support/App" "$H/Library/Caches/foo" "$H/Documents/notes" \
  "$H/proj" "$H/.config/tool" "$H/.cache/x" "$H/extra/keep" "$H/extra/other"
touch "$H/git/org/repo/.git/HEAD" "$H/git/org/repo/README.md" "$H/git/org/worktree/.git" "$H/proj/a" "$H/proj/b"
ln -s "$H/git" "$H/link"
printf '%s\n' '# extra entries' '' '~/extra/keep' > "$RM_GATE_CONFIG"

expect() {
  local want="$1" dir="$2"; shift 2
  (cd "$dir" && "$gate" "$@") >/dev/null 2>&1
  local got=$?
  local shown="${*//$H/~}"
  if [ "$want" = refuse ] && [ $got -ne 64 ]; then echo "FAIL expected refusal (got $got): rm $shown"; fail=1
  elif [ "$want" = pass ] && [ $got -ne 0 ]; then echo "FAIL expected pass-through (got $got): rm $shown"; fail=1
  else echo "ok   $want: rm $shown"; fi
}

EMPTY=
expect refuse "$H" -rf "$H"
expect refuse "$H" -rf "$H/"
expect refuse "$H" -rf "$H/$EMPTY"
expect refuse "$H" -rf "$H/git/$EMPTY"
expect refuse "$H" -rf -- "$H/git"
expect refuse "$H" -fr "$H/Library"
expect refuse "$H" -rf "$H/LIBRARY"
expect refuse "$H" -R "$H/Documents"
expect refuse "$H" -rf "$H/Library/Application Support/App"
expect refuse "$H" -rf "$H/.config"
expect refuse "$H" -rf "$H/.config/tool"
expect refuse "$H" -rf "$H/proj"
expect refuse "$H" -rf "$H/git/org"
expect refuse "$H" -rf "$H/git/org/repo"
expect refuse "$H" -rf "$H/git/org/repo/.git"
expect refuse "$H" -rf "$H/link/"
expect refuse "$H" -rf "$H/extra/keep"
expect refuse "$H" -rf "$H/extra/keep/../keep/"
expect refuse "$H" -rf "$H/git/$EMPTY/org/repo/dist"
expect refuse "$H" -rf "$H"/*
expect refuse "$H/git/org/repo" -rf $(cd "$H/git/org/repo" && echo *)
expect refuse "$H/git/org/repo" -rf README.md dist node_modules src
expect refuse "$H" -rf /
expect refuse "$H" -rf //
expect refuse "$H" -rf /Applications
expect refuse "$H" -rf /Users
expect refuse "$H" -rf /tmp/
expect refuse "$H" -rf /private/tmp
expect refuse "$H" -rf "/$EMPTY"*
expect refuse "$H" -rf "$H/.cache/x" "$H/git/$EMPTY"

expect pass "$H" -rf "$H/git/org/repo/node_modules"
expect pass "$H" -rf "$H/git/org/repo/dist" "$H/git/org/repo/node_modules"
expect pass "$H/git/org/repo" -rf dist node_modules
expect pass "$H/git/org/repo" -rf ./dist
expect pass "$H" -rf "$H/git/org/worktree"
expect pass "$H" -rf "$H/Library/Caches/foo"
expect pass "$H" -rf "$H/.cache/x"
expect pass "$H" -rf "$H/proj/a" "$H/proj/b"
expect pass "$H" -rf "$H/extra/other"
expect pass "$H" -rf "$H/link"
expect pass "$H" -rf "$H/does-not-exist"
expect pass "$H" -rf "$H/git/org/repo/dist//"
expect pass "$H" -rf ""
expect pass "$H" -rf
expect pass "$H" -f "$H/proj/a"
expect pass "$H" "$H/proj/a"
expect pass "$H" -d "$H/proj"
expect pass "$H" "$H/proj/a" -rf
expect pass "$H" -rf /tmp/rm-gate-test-does-not-exist
expect pass "$H" -rf .
expect pass "$H/git/org/repo/src" -rf ..
expect pass "$H" -rf /tmp
expect refuse "$H" -rf /System/Volumes/Data/Users
expect pass "$H" -rf "$H/git/org/repo/src/.."

out=$(cd "$H/git/org/repo" && "$gate" -rf -- dist "a b" 2>&1)
if [ "$out" = "-rf -- dist a b" ]; then echo "ok   arguments passed through unchanged"; else echo "FAIL arguments changed: $out"; fail=1; fi

many=()
for i in $(seq 1 3000); do many+=("$H/git/org/repo/dist/f$i"); done
t0=$SECONDS
"$gate" -rf "${many[@]}" >/dev/null 2>&1 || { echo "FAIL 3000 operands refused"; fail=1; }
if [ $((SECONDS - t0)) -le 2 ]; then echo "ok   3000 operands in $((SECONDS - t0))s"; else echo "FAIL 3000 operands took $((SECONDS - t0))s"; fail=1; fi

if [ -s "$RM_GATE_LOG" ]; then echo "ok   refusals logged"; else echo "FAIL nothing logged"; fail=1; fi
/bin/rm -rf "$sandbox"
exit $fail
