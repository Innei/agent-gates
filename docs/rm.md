# rm

A `rm` shim that refuses a recursive `rm` (`-r`/`-R`) when, after the shell has expanded every variable and glob, it would remove a folder you can't afford to lose.

## Why

Agents are usually told not to write `rm -rf ~`, and Claude Code ships its own `rm` check. Neither one helps with this:

```sh
rm -rf "$HOME/git/$REPO"      # REPO unset: every repository
rm -rf "$ROOT/$SUB/"*         # SUB empty: everything in ROOT
```

The command text looks harmless. What it removes depends on values nobody printed. A check has to look at the operands `rm` actually receives, which is what a shim on `PATH` sees.

Claude Code's own shim (`~/.claude/rm-guard/…/rm`) only refuses the home folder, the folders above it and system folders. In a sandbox copy of it, `rm -rf "$HOME/git/$REPO"` with `REPO` unset removed all of `git/`, and `rm -rf "$HOME/$X"` with `X=Library` removed `Library/`. Other agents (Codex, opencode, OMP, …) don't get that shim at all.

## What it refuses

With `-r` or `-R` among the options, after resolving each operand with `cd -P` (symlinks, `..`, `/tmp` → `/private/tmp`, upper or lower case):

| Operand | Example |
|---|---|
| `/`, or anything directly inside `/`, `/private`, `/private/var`, `/Volumes` | `rm -rf "/$EMPTY"*`, `rm -rf /Users` |
| The home folder, anything directly inside it, any folder above it | `rm -rf "$HOME/$EMPTY"`, `rm -rf ~/.ssh` |
| `~/git`, `~/Library`, `~/Library/{Application Support,Containers,Group Containers,Mobile Documents}`, `~/Documents`, `~/.config`, `~/.claude`, `~/.local`, `~/.local/share`, and everything directly inside them | `rm -rf "$HOME/git/$REPO"`, `rm -rf ~/Library/Application\ Support/Some\ App` |
| A git repository under home (a folder holding a `.git` folder, not a worktree's `.git` file) | `rm -rf ~/git/org/repo` |
| A repository's `.git` folder | `rm -rf .git` |
| Every visible entry of one of the folders above | `rm -rf *` at a repository root |
| A path with an empty segment, `a//b` | `rm -rf "$ROOT/$SUB/dist"` with `SUB` empty |

Everything else goes straight to `/bin/rm` unchanged: `rm -rf node_modules dist`, `rm -rf ~/Library/Caches/foo`, a worktree, a symlink without a trailing slash (rm removes the link, not its target), and any `rm` without `-r`.

A refusal exits 64, removes nothing, tells the agent to print the path and confirm it is the one intended before bypassing with `/bin/rm`, and appends a line with the caller to `~/Library/Logs/rm-gate.log`.

## Your own folders

Add lines to `~/.config/rm-gate/protected`:

```
~/Projects/*        # the folder, everything directly inside it, and the folders above it
/Volumes/Data/work  # just that folder and the folders above it
```

When you really mean it, call `/bin/rm` yourself.
