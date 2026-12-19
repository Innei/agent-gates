# agent-gates

Shims for macOS that refuse the commands an AI coding agent can use to wreck the machine it runs on: kill every app at once, delete a folder through a variable that came out empty, or throw away work git can't bring back.

They sit in `~/.local/bin`, ahead of the real tools on `PATH`, so every agent gets them (Claude Code, Codex, opencode, OMP, …) whatever its own permission rules say. They check the arguments the command actually receives, after the shell has expanded variables and globs, which is something a check on the command text can't do. Anything they don't refuse goes straight to the real binary.

| Gate | Refuses | Details |
|---|---|---|
| `pkill` | `-f`, and any option written after the pattern (BSD `pkill` reads it as another pattern) | [docs/pkill.md](docs/pkill.md) |
| `killall` | `-m`, and `-u`/`-t` with no process name | [docs/pkill.md](docs/pkill.md) |
| `rm` | a recursive `rm` that reaches `/`, home, `~/git`, `~/Library`, a repository, … | [docs/rm.md](docs/rm.md) |
| `git` | `reset --hard`, `checkout .`, `clean -fdx`, `stash clear`, `branch -D` and `push --force` when they would lose uncommitted, untracked, unmerged or remote work | [docs/git.md](docs/git.md) |

A refusal exits 64, says what to do instead, and is logged with the calling process to `~/Library/Logs/<gate>.log`, so you can tell which agent tried.

## Install

```sh
./test.sh
./install.sh            # copies bin/* to ~/.local/bin
```

`~/.local/bin` has to come first on `PATH` for every shell, including the non-interactive ones that agents and GUI apps start. Put it in `~/.zshenv`, not only `~/.zshrc` or `~/.zprofile`:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

`install.sh` checks which binary each name resolves to and tells you when it isn't the gate. Claude Code puts its own `rm` check ahead of everything on `PATH`; that check hands over to the next `rm` on `PATH`, which is this one, so both run.

## Limits

These are guard rails, not a sandbox.

- An absolute path (`/bin/rm`, `/usr/bin/pkill`, `/usr/bin/git`) gets past them, and so do GUI apps that bundle their own `git`.
- `kill` is a shell builtin and can't be shimmed: `pgrep … | xargs kill`, `kill 0`, `kill -9 $(lsof -t -i:3000)` are not covered.
- Deleting without `rm` or `git` is not covered: `find -delete`, `rsync --delete`, `shutil.rmtree`, `fs.rmSync`.

Keep backups (Time Machine) for what gets through, and pair the gates with rules in your agent instructions (`CLAUDE.md`, `AGENTS.md`, …), for example:

> Never kill processes by pattern (`pkill -f`, `killall`, `pgrep | xargs kill`). Find the PID with `lsof -nP -iTCP:<port> -sTCP:LISTEN -t` or `pgrep -lf`, check it, then `kill <pid>`.
>
> Before a recursive delete built from a variable or a glob, print what it expands to. Only remove what you created in this task.

## License

MIT
