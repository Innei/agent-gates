#!/bin/bash
here="$(cd "$(dirname "$0")" && pwd)"
fail=0
for t in "$here"/test/*.sh; do
  echo "== ${t##*/}"
  /bin/bash "$t" || fail=1
done
exit $fail
