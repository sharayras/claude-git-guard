# claude-git-guard

A tiny `git` wrapper that blocks destructive git commands — and, unlike Claude
Code hooks, **also protects sub-agents**.

## The problem

Claude Code lets you define `PreToolUse` hooks to block dangerous commands
(for example, refusing `git stash`). But those hooks **do not apply to
sub-agents** spawned via the `Agent` / `Task` tool
([anthropics/claude-code#27661](https://github.com/anthropics/claude-code/issues/27661)).

The same is true for `permissions.deny` rules. A sub-agent can run:

```
git stash
git reset --hard
git restore .
```

…and silently destroy uncommitted work, with no guard in the way. There is
currently no configuration flag to force hook/permission inheritance.

## The approach

Instead of relying on Claude Code, `git-guard` intercepts at the **OS level**.
It is a small `bash` script named `git`, placed early on your `PATH`. Every
process — your main session *and* every sub-agent — resolves `git` to the
wrapper first. The wrapper:

- **blocks** destructive commands with an explanatory message,
- **delegates** everything else, untouched, to the real `git` binary.

Because it works through `PATH` resolution, it covers anything that runs `git`
in a shell — sub-agents included.

## Blocked commands

| Command | Why |
|---|---|
| `git stash` (and `pop` / `save` / `push` / `clear`) | discards uncommitted work |
| `git reset --hard` | permanently overwrites the working tree |
| `git restore <path>` | overwrites working-tree changes |
| `git checkout -- <files>` | discards local modifications |
| `git push --force` / `-f` / `--force-with-lease` | can overwrite remote history |
| `git clean -f` | permanently deletes untracked files |
| `git branch -D` | force-deletes an unmerged branch |

Explicitly **allowed**: `git stash list` / `show` / `apply` / `drop`,
`git restore --staged` (pure unstage), `git reset` (soft/mixed),
`git checkout <branch>` — and every other git command.

## Install

```sh
git clone https://github.com/sharayras/claude-git-guard.git
cd claude-git-guard
./install.sh
```

`install.sh` copies `bin/git` to `~/bin/git` and makes it executable. On Git
Bash, `~/bin` is already first on `PATH`, so no further setup is needed — open
a new shell and check:

```sh
which git      # -> ~/bin/git
```

For other shells, add the install directory to the front of your `PATH`:

```sh
export PATH="$HOME/bin:$PATH"
```

To install elsewhere: `./install.sh /custom/dir`.

## Usage

Nothing to do — it is transparent. Destructive commands print a block message
and exit `1`:

```
===============================================================
 git-guard: DESTRUCTIVE COMMAND BLOCKED
   git stash

 Reason: git stash (create/pop/clear) discards uncommitted work.

 Alternatives:
   - git worktree add <path>  (isolate without touching the tree)
   - git commit               (create a clean restore point)
   - ask the parent / the user

 One-off bypass (if legitimate): GIT_GUARD_OFF=1 git ...
===============================================================
```

### Bypass

When you genuinely need a blocked command:

```sh
GIT_GUARD_OFF=1 git stash
```

## Fail-safe

If the wrapper cannot find the real `git`, or cannot confidently parse the
command, it **delegates** rather than blocks. It only ever blocks when it is
certain the command is destructive — it will not get in the way of normal
work.

## Tests

```sh
./test/test.sh
```

Runs 18 checks (delegation + blocking + bypass). Destructive cases run inside a
throw-away temp repo, so the suite is safe even if a rule regresses.

## How it works

1. Find the real `git` on `PATH`, skipping the wrapper's own directory.
2. Honor `GIT_GUARD_OFF=1` (immediate delegation).
3. Parse the git sub-command, skipping global options (`-C`, `-c`, …).
4. Match the sub-command against the destructive ruleset.
5. Block with a message, or `exec` the real `git`.

Single file, `bash` only, no dependencies. Read it: [`bin/git`](bin/git).

## Limitations

- Bypassed if `git` is invoked by **absolute path** (`/usr/bin/git stash`).
  Keep the wrapper early on `PATH`; normal tooling resolves `git` via `PATH`.
- Shell-level only — it guards `git` invocations, not direct libgit2 calls.

## License

MIT — see [LICENSE](LICENSE).
