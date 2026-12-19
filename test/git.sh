#!/bin/bash
here="$(cd "$(dirname "$0")" && pwd)"
gate="$here/../bin/git"
sandbox="$(cd "$(mktemp -d)" && pwd -P)"
export HOME="$sandbox"
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$sandbox/gitconfig"
export GIT_GATE_LOG="$sandbox/git-gate.log"
export GIT_GATE_SCRATCH="$sandbox/scratch"
unset GIT_DIR GIT_WORK_TREE
for candidate in $(type -ap git); do
  grep -q 'git-gate:' "$candidate" 2>/dev/null || { export GIT_GATE_REAL="$candidate"; break; }
done
fail=0
g() { "$gate" "$@"; }

cat >"$GIT_CONFIG_GLOBAL" <<'EOF'
[user]
  name = gate test
  email = gate@test.invalid
[init]
  defaultBranch = main
[alias]
  nuke = reset --hard
  st = status --short
EOF

git init -q --bare "$sandbox/remote.git"
R="$sandbox/repo"
git init -q "$R"
cd "$R" || exit 1
mkdir dir
echo a >a.txt; echo b >b.txt; echo c >dir/c.txt
git add -A && git commit -qm init
git remote add origin "$sandbox/remote.git"
git push -q origin main
git branch merged
git checkout -qb feat && echo f >f.txt && git add f.txt && git commit -qm feat && git push -q origin feat
git checkout -q main
git worktree add -q "$sandbox/wt" -b wt-branch
echo scratch >"$sandbox/wt/scratch.txt"
echo changed >>a.txt; echo changed >>b.txt; echo changed >>dir/c.txt
echo untracked >u.txt; echo new >dir/new.txt; echo ignored-secret >.env; echo .env >.git/info/exclude

expect() {
  local want="$1"; shift
  local where="$R"
  if [ "$1" = in ]; then where="$2"; shift 2; fi
  (cd "$where" && "$gate" "$@") >"$sandbox/out" 2>&1
  local got=$?
  local shown="git $*"
  case "$want" in
    refuse) [ $got -eq 64 ] && echo "ok   refuse: $shown" || { echo "FAIL expected refusal (got $got): $shown"; sed 's/^/     /' "$sandbox/out" | head -5; fail=1; } ;;
    pass) [ $got -eq 0 ] && echo "ok   pass: $shown" || { echo "FAIL expected pass (got $got): $shown"; sed 's/^/     /' "$sandbox/out" | head -5; fail=1; } ;;
    *) [ $got -eq "$want" ] && echo "ok   exit $want: $shown" || { echo "FAIL expected exit $want (got $got): $shown"; fail=1; } ;;
  esac
}

check() {
  if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}

expect refuse reset --hard
expect refuse reset --hard HEAD
expect refuse reset --merge
expect refuse in "$sandbox" -C "$R" reset --hard
expect refuse nuke
expect refuse -c alias.zap='clean -fd' zap
expect refuse checkout .
expect refuse checkout -- .
expect refuse checkout HEAD -- .
expect refuse checkout -- dir
expect refuse checkout :/
expect refuse checkout -- '*.txt'
expect refuse in "$R/dir" checkout ..
expect refuse checkout -f feat
expect refuse checkout --force feat
expect refuse restore .
expect refuse restore --worktree --staged .
expect refuse restore --source=HEAD~0 -- dir
expect refuse switch -f feat
expect refuse switch --discard-changes feat
expect refuse clean -f
expect refuse clean -fd
expect refuse clean -fdx
expect refuse clean --force -d
expect refuse clean -fX
expect refuse clean -f dir
expect refuse rm -rf --quiet dir
expect refuse stash clear
expect refuse stash drop
expect refuse branch -D feat
expect refuse branch --delete --force feat
expect refuse branch -M merged
expect refuse worktree remove --force "$sandbox/wt"
expect refuse push --force
expect refuse push -f origin main
expect refuse push -uf origin main
expect refuse push origin +main
expect refuse push origin :feat
expect refuse push --delete origin feat
expect refuse push origin -d feat
expect refuse push --mirror
expect refuse push --prune origin
expect refuse reflog expire --expire=now --all
expect refuse reflog delete HEAD@{0}
expect refuse gc --prune=now
expect refuse prune
expect refuse update-ref -d refs/heads/feat
expect refuse filter-branch --tree-filter true HEAD

check "modified files kept" '[ "$(git status --porcelain --untracked-files=no | wc -l | tr -d " ")" = 3 ]'
check "untracked files kept" '[ -f u.txt ] && [ -f dir/new.txt ] && [ -f .env ] && [ -f "$sandbox/wt/scratch.txt" ]'
check "branches kept" 'git rev-parse -q --verify feat >/dev/null && git rev-parse -q --verify merged >/dev/null'
check "remote kept" 'git ls-remote --heads origin feat | grep -q feat'
check "refusals logged" '[ -s "$GIT_GATE_LOG" ]'

at_terminal() {
  local want=$1; shift
  script -q /dev/null "$@" </dev/null >"$sandbox/out" 2>&1
  local got
  got=$(tr -d '\r' <"$sandbox/out" | grep -o 'exit=[0-9]*' | tail -1)
  if [ "$got" = "exit=$want" ]; then echo "ok   at a terminal, exit $want: ${*: -1}"; else echo "FAIL at a terminal, expected exit=$want, got $got: ${*: -1}"; fail=1; fi
}
person=(env -u CLAUDECODE -u AI_AGENT GIT_GATE_AGENT_NAMES=none)
for v in $(compgen -e | grep '^CODEX_'); do person+=(-u "$v"); done
at_terminal 64 "${person[@]}" CLAUDECODE=1 /bin/bash -c "cd '$R' && '$gate' reset --hard; echo exit=\$?"
at_terminal 64 "${person[@]}" CODEX_THREAD_ID=x /bin/bash -c "cd '$R' && '$gate' reset --hard; echo exit=\$?"
at_terminal 64 env -u CLAUDECODE -u AI_AGENT GIT_GATE_AGENT_NAMES=bash /bin/bash -c "cd '$R' && '$gate' reset --hard; echo exit=\$?"
check "terminal refusals kept changes" '[ "$(git status --porcelain --untracked-files=no | wc -l | tr -d " ")" = 3 ]'
at_terminal 0 "${person[@]}" /bin/bash -c "cd '$R' && '$gate' stash list; echo exit=\$?"
cp a.txt "$sandbox/a.saved"
at_terminal 0 "${person[@]}" /bin/bash -c "cd '$R' && '$gate' checkout -- . ; echo exit=\$?"
check "a person at a terminal can discard" '[ -z "$(git status --porcelain --untracked-files=no)" ]'
cp "$sandbox/a.saved" a.txt; echo changed >>b.txt; echo changed >>dir/c.txt

S="$sandbox/scratch/clone"
git clone -q "$sandbox/remote.git" "$S" && echo x >>"$S/a.txt" && echo y >"$S/junk"
expect pass in "$S" reset --hard
expect pass in "$S" clean -fdx
check "scratch clone cleaned" '[ ! -f "$S/junk" ] && [ "$(cat "$S/a.txt")" = a ]'
expect refuse in "$S" push --force origin main

expect pass status
expect pass st
expect pass log --oneline -1
expect pass diff --stat
expect pass --version
expect 128 rev-parse --verify does-not-exist
expect pass stash list
expect pass clean -n -d
expect pass clean --dry-run -fdx
expect pass checkout feat -- f.txt
expect pass restore --staged .
expect pass reset --soft HEAD
expect pass reset --keep HEAD
expect pass branch -D merged
expect pass branch -d -r origin/feat
expect pass worktree list
expect pass push --dry-run --force origin main
expect pass checkout -- a.txt
check "explicit file restored" '[ "$(cat a.txt)" = a ]'
expect pass restore b.txt dir/c.txt
expect pass clean -f u.txt
check "explicit untracked file removed" '[ ! -f u.txt ]'
/bin/rm dir/new.txt f.txt
expect pass reset --hard HEAD
expect pass checkout feat
expect pass checkout main
expect pass clean -f
expect pass rm -rf --quiet --cached dir
git reset -q
echo more >>a.txt && git commit -qam more
expect pass push origin main
git commit -q --amend -m amended
expect pass push --force-with-lease origin main
expect pass push origin feat:feat2

real=$(command -v git)
t0=$(date +%s)
for i in $(seq 1 100); do "$gate" rev-parse --git-dir >/dev/null; done
t1=$(date +%s)
for i in $(seq 1 100); do "$real" rev-parse --git-dir >/dev/null; done
t2=$(date +%s)
echo "info 100x rev-parse: gate $((t1 - t0))s, real $((t2 - t1))s"
check "gate overhead under 1s per 100 calls" '[ $(( (t1 - t0) - (t2 - t1) )) -le 1 ]'

cd /
/bin/rm -rf "$sandbox"
exit $fail
