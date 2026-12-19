# pkill-gate

`pkill` and `killall` shims for macOS. They refuse the forms an AI coding agent can use to kill every terminal, Electron app and browser tab on your machine at once:

- `pkill -f …` (match against full command lines)
- `pkill` with an option written **after** the pattern, such as `pkill -f vite -n`
- `killall -m …` (regex against every process name)
- `killall -u <user>` or `-t <tty>` with no process name (every process you own)

Everything else goes straight through to `/usr/bin/pkill` and `/usr/bin/killall`.

## What happened

An agent wanted to stop the newest Vite dev server and ran:

```sh
pkill -f "vite/bin/vite.js" -n
```

Four seconds later every Electron app had restarted, every browser tab showed a crash page, and every terminal pane had closed, taking the other agents running in them along. Nothing in the system log said who did it. It was the second time. The first one was even shorter:

```sh
pkill -f cat
```

The agent meant to stop a stray `cat`. Every app on the machine quit instead, because every one of them runs from `/Applications/…`, and "Appli**cat**ions" contains `cat`.

## Why this is a macOS problem

**1. BSD `pkill` stops reading options at the first pattern.**
macOS ships the BSD `pkill`, which parses its arguments with POSIX `getopt`: option parsing ends at the first argument that is not an option. Linux ships the procps `pkill`, which uses GNU `getopt_long`. That one reorders the arguments, so options can come after the pattern.

So the same command means two different things:

| | `pkill -f "vite/bin/vite.js" -n` |
|---|---|
| Linux (procps) | kill the newest process whose command line contains `vite/bin/vite.js` |
| macOS (BSD) | kill **every** process whose command line contains `vite/bin/vite.js` **or `-n`** |

On macOS the trailing `-n` is read as a second pattern, not as "newest only". Agents learned their shell habits mostly from Linux, where this command is fine.

**2. With `-f`, the pattern is checked against every argument of every process.**
Chromium and Electron start their helper processes (renderers, GPU, utilities) with dozens of `--switches`, and many of them contain `-n`. One stray pattern matches all of them, in every Electron app and every Chromium-based browser at once. Terminal apps built on web tech go down too, and when a terminal closes, the shells inside get SIGHUP.

You can see it for yourself without killing anything:

```sh
pgrep -lf "vite/bin/vite.js" -n | wc -l   # BSD: -n is a pattern; 87 matches on my machine
pgrep -n -lf "vite/bin/vite.js" | wc -l   # options first: 1 match
```

**3. macOS paths are full of common words.**
Every app's command line starts with `/Applications/…`, and system daemons live under paths such as `/usr/libexec/locationd` and `…/UserNotificationsCore.framework/…`. A short pattern like `cat` is a substring of all of them:

```sh
pgrep -f cat | wc -l    # 288 processes on my machine, 198 of them under /Applications
pgrep -x cat | wc -l    # 2 actual cat processes
```

On Linux, apps don't share one directory whose name contains a common word, so the same mistake usually hits a few processes, not everything.

**4. It looks like a crash.**
`pkill` sends SIGTERM. The unified log records that the processes died, not who sent the signal. You get "renderer gone: killed, exitCode 15" in an app's own log, and that's all.

**5. You can't patch the real binary.**
`/usr/bin/pkill` is protected by System Integrity Protection. A shim that comes earlier on `PATH` is the only system-wide hook available without turning SIP off.

## What about killall?

macOS `killall` matches the exact process name by default, not the full command line, and it reads options wherever they appear. `killall cat` hits only real `cat` processes, and `killall cat -9` sends SIGKILL as intended. Two forms are still dangerous, and you can preview both with `-s`, which prints the kills without sending them:

```sh
killall -s -m Helper | wc -l    # 177: every Chromium and Electron helper process
killall -s -m cat | wc -l       # 29: usernotificationsd, communicationtrustd, …
killall -s -u "$USER" | wc -l   # 1370: with no name, -u means every process you own
```

`-m` is an unanchored regex. The man page warns that "a single dot will match any process". `-u` looks like a filter but works as "everything owned by this user" when no name follows it.

## What it allows and refuses

| Command | Result |
|---|---|
| `pkill node`, `pkill -x node`, `pkill -9 node`, `pkill -TERM node` | passed to `/usr/bin/pkill` |
| `pkill -n -x node`, `pkill -u $USER node`, `pkill -P 123 node` | passed |
| `pkill -f …`, `pkill -lf …`, `pkill -9lf …` | refused, exit 64 |
| `pkill node -9`, `pkill -f vite -n` | refused, exit 64 |
| `killall node`, `killall -9 node`, `killall node -9`, `killall -u $USER node` | passed to `/usr/bin/killall` |
| `killall -s -m …`, `killall -d -m …`, `killall -s -u $USER` | passed: dry runs that only print |
| `killall -m …`, `killall -vm …`, `killall -9 -m …` | refused, exit 64 |
| `killall -u $USER`, `killall -t ttys001` (no name) | refused, exit 64 |

A refusal prints what to do instead (find the PID with `lsof -t` or `pgrep -lf`, read it, `kill <pid>`), so an agent can recover on its own. Each refusal is appended to `~/Library/Logs/pkill-gate.log` together with the calling process, so you can tell which agent tried.

## Install

```sh
git clone https://github.com/Innei/pkill-gate
cd pkill-gate
./test.sh
./install.sh            # copies pkill and killall to ~/.local/bin
```

`~/.local/bin` has to come before `/usr/bin` on `PATH` for every shell, including the non-interactive ones agents start. Put it in `~/.zshenv`, not only `~/.zshrc`:

```sh
export PATH="$HOME/.local/bin:$PATH"
```

`install.sh` checks which `pkill` and `killall` your shell finds and tells you if it isn't the gate. Agents that are already running pick it up on their next `pkill` call, because `PATH` is searched each time a command runs.

When you really do need it yourself, call the real binary: `/usr/bin/pkill -f …` or `/usr/bin/killall -m …`.

## Limits

This is a guard rail, not a sandbox.

- Calling `/usr/bin/pkill` or `/usr/bin/killall` by absolute path gets past it.
- `pgrep … | xargs kill` and `kill -TERM -1` are not covered.

Pair it with a line in your agent instructions (`CLAUDE.md`, `AGENTS.md`, …):

> Never kill processes by pattern (`pkill -f`, `killall`, `pgrep | xargs kill`). Find the PID with `lsof -nP -iTCP:<port> -sTCP:LISTEN -t` or `pgrep -lf`, check it, then `kill <pid>`.

## License

MIT
