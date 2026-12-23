# git

A `git` shim that refuses the commands that throw away work git can't bring back: uncommitted changes, untracked files, unmerged branches, remote history, and the reflog.

## Why

Committed work survives almost anything: `git reflog` finds it again. What doesn't survive is what never made it into a commit. An agent that runs `git checkout .` to "start clean", `git clean -fdx` to fix a build, or `git reset --hard` after a failed attempt, deletes the user's own edits along with its own. Agents also force-push over branches other people use. The rules most agent instructions include, such as "never discard changes you did not create", depend on the agent remembering them. This gate checks the state of the repository at the moment the command runs.

## What it refuses

| Command | Refused when |
|---|---|
| `reset --hard`, `reset --merge` | tracked files have uncommitted changes |
| `checkout .`, `checkout -- dir`, `checkout HEAD -- '*.ts'`, `restore .`, `restore :/`, `rm -f dir` | the pathspec is broad (`.`, `..`, `:/`, a glob, a folder) and has uncommitted changes under it |
| `checkout -f`, `switch -f`, `switch --discard-changes` | tracked files have uncommitted changes |
| `clean -f`, `-fd`, `-fdx`, `-fX` | a dry run (`git clean -n` with the same options) would delete anything |
| `stash clear`, `stash drop` | always |
| `branch -D`, `branch -d -f` | the branch has commits in neither HEAD nor its upstream |
| `branch -M`, `branch -C` | always: they overwrite a branch |
| `worktree remove --force` | the worktree has uncommitted or untracked files |
| `push --force`, `-f`, `+refspec`, `--delete`, `-d`, `:branch`, `--mirror`, `--prune` | always; `--force-with-lease` and `--dry-run` pass |
| `reflog expire`, `reflog delete`, `gc --prune=now`, `prune`, `update-ref -d`, `filter-branch`, `filter-repo` | always |

Aliases are expanded first, so `git nuke` with `alias.nuke = reset --hard` is checked as `reset --hard`.

What passes: anything that loses nothing (`reset --hard` on a clean tree, `clean -f` with nothing to clean, `branch -D` on a merged branch), `restore --staged`, `rm --cached`, interactive `-p` and `-i` modes, and discards that name exact files (`git checkout -- src/a.ts`, `git clean -f tmp.log`). Naming a file is a deliberate act; `.` usually isn't.

Repositories under `$TMPDIR`, `/tmp`, `/private/var/folders`, `~/Library/Caches` and `~/.cache` are scratch clones that tools like Homebrew, zinit or npm reset and clean on their own, so the local-discard rules don't apply there. Set `GIT_GATE_SCRATCH` (a `:`-separated list) to change the list. Push and history rules apply everywhere.

## Cost

The gate finds the next `git` on `PATH` after itself and `exec`s it. Commands outside the list above go straight through after a `bash` start, about 4 ms a call on an M-series Mac. Gated commands run one or two extra `git` reads (`status`, `clean -n`, `merge-base`).

## Your own use

At a terminal, the gate lets you through: when stdin and stderr are both a terminal and nothing points at an agent, it hands the command to git unchecked. It points at an agent when:

- the environment has `CLAUDECODE`, `AI_AGENT`, or a variable starting with `CODEX_`, `OPENCODE`, `OMP_`, `FX_`, `AMP_`, `GROK_` or `KIMI_`, or `CURSOR_AGENT` or `GEMINI_CLI`, or
- a parent process is named `claude`, `codex`, `omp`, `opencode`, `fx`, `grok`, `amp`, `kimi`, `cursor-agent`, `gemini`, `droid`, `aider` or `goose` (`GIT_GATE_AGENT_NAMES` replaces the list).

The second check is there because some agents run commands in a pseudo-terminal, which looks like a person typing. An agent this list doesn't know, running in a pty, gets through: add its process name.

IDE actions have no terminal, so they are still checked: VS Code's "Discard All Changes" runs `git checkout` over the changed files in one call, which passes when it names files and is refused when it names a folder or `.`. Once you have confirmed the command is exactly what you meant, get past the gate by calling `/usr/bin/git` (or wherever your git lives) directly. Refusals are logged to `~/Library/Logs/git-gate.log` with the calling process.
