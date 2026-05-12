# claude-code-retros

A Claude Code plugin that auto-captures session retrospectives so observations don't evaporate when sessions end.

## What it does

After every substantive Claude Code session, a Stop hook spawns a backgrounded `claude --resume --fork-session -p` subprocess. The forked session inherits the parent's full transcript, picks a topic slug, captures observations (learnings, dead ends, mental-model corrections, capability gaps, etc.), and writes a markdown retro to the **current project's `.claude/retros/`** (or `~/.claude/retros/` for sessions outside a git repo). Parent session is never blocked.

Periodically you run `/retro` — Claude groups the **current project's** unprocessed retros into bodies of work, surfaces patterns, diagnoses root causes, and proposes structural follow-ups (CLAUDE.md edits, memory entries, skill changes, tooling unblocks). You confirm; the actions land. Reviewed retros get a `## Processed:` section appended in place.

Other projects' retros are never visible from inside a project. Pass `--global` to `/retro` to review the user-level (no-project) retros instead.

The two stages are deliberately decoupled: capture is cheap and unilateral (just writes a file), action is human-gated.

## Install

### On the machine where you developed it (already installed)

`~/.claude/settings.json` already has:

```json
"extraKnownMarketplaces": {
  "claude-code-retros": {
    "source": { "source": "directory", "path": "/Users/<you>/projects/claude-code-retros" }
  }
},
"enabledPlugins": {
  "retros@claude-code-retros": true
}
```

### On a fresh machine

1. `git clone <this-repo> ~/projects/claude-code-retros`
2. Add to `~/.claude/settings.json`:
   ```json
   "extraKnownMarketplaces": {
     "claude-code-retros": {
       "source": { "source": "directory", "path": "/Users/<you>/projects/claude-code-retros" }
     }
   },
   "enabledPlugins": {
     "retros@claude-code-retros": true
   }
   ```
   (Or push to GitHub and use a `"source": "github"` form — see below.)
3. Restart Claude Code. `/capture-retro` and `/retro` should appear in the skill list.

### From GitHub (for cross-machine sync)

Push this repo to GitHub, then on each machine:

```json
"extraKnownMarketplaces": {
  "claude-code-retros": {
    "source": { "source": "github", "repo": "<you>/claude-code-retros" }
  }
}
```

## Slash commands

- **`/capture-retro`** — manually invoke a retro for the current session. Picks a topic slug, computes the path (project `.claude/retros/` or user-level), writes the file. Normally fires automatically; manual invocation is for edge cases.
- **`/retro`** — review the current project's unprocessed retros, or pass `--global` to review user-level (no-project) ones. Groups by body of work, surfaces patterns, diagnoses with conviction, proposes concrete actions.
- **`/auto-retro`** — autonomous variant of `/retro`. Conservative auto-apply (memory entries, additive project CLAUDE.md edits, no-action items); everything ambiguous or high-blast-radius is deferred to a per-run summary file at `<retros>/auto-retro-<datetime>.md`. Never asks the user anything — safe to drop into `/loop` or any background context. Same `--global` flag for user-level scope. Summary files are themselves first-class retros — they appear in the `/retro` queue and the unprocessed-retros counter alongside raw `/capture-retro` retros, so deferred items get reviewed by the human in the next `/retro` pass.

Other projects' retros are never visible from inside a project — `cd` to that project to review them.

## Status line indicator (optional, manual)

The plugin can't own your status line because it's a single user-level setting. Add this snippet to `~/.claude/statusline-command.sh` if you want a context-aware `retros:N` indicator (counts the current project's retros if you're in a git repo, else the user-level bucket):

```bash
# Build unprocessed-retros segment: count retro files lacking a `## Processed:` section.
# Project-scoped: current project's .claude/retros/ if in a git repo, else user-level.
retro_part=""
retro_dir=""
if [ -n "$cwd" ]; then
  project_root=$(git -C "$cwd" --no-optional-locks rev-parse --show-toplevel 2>/dev/null)
  if [ -n "$project_root" ]; then
    retro_dir="$project_root/.claude/retros"
  fi
fi
if [ -z "$retro_dir" ]; then
  retro_dir="$HOME/.claude/retros"
fi
if [ -d "$retro_dir" ]; then
  unprocessed=$(grep -L "^## Processed:" "$retro_dir"/*.md 2>/dev/null | wc -l | tr -d ' ')
  if [ "${unprocessed:-0}" -gt 0 ] 2>/dev/null; then
    retro_part="retros:${unprocessed}"
  fi
fi
```

Then append `[ -n "$retro_part" ] && parts+=("$retro_part")` wherever your script assembles its parts array.

The snippet expects `$cwd` to be set earlier in your statusline script (the default scaffold extracts it from the input JSON).

## Architecture (one-liner per piece)

- **`hooks/auto-retro-stop.sh`** — Stop hook. Five guards (loop guard, transcript exists, trivial-skip, session_id, marker dedup). Spawns `nohup claude -p --resume <sid> --fork-session --settings '{"disableAllHooks":true}' --strict-mcp-config --permission-mode bypassPermissions --allowedTools "Bash,Read,Write,Glob,Grep" -- "<prompt>" &`. Exits 0 — never blocks parent.
- **`commands/capture-retro.md`** — the skill the fork (or you) invokes. Picks topic slug, runs `git rev-parse --show-toplevel` to choose project vs user-level path, writes `<retro-dir>/<datetime>-<slug>.md`.
- **`commands/retro.md`** — the review facilitator. Project-scoped by default; `--global` opts into user-level. Diagnoses with conviction, recommends concrete actions.

## Storage

- **Project retros** (default when session is in a git repo): `<project_root>/.claude/retros/<datetime>-<topic-slug>.md` — markdown, append-only.
- **User-level retros** (sessions outside any git repo): `~/.claude/retros/<datetime>-<topic-slug>.md`.
- **Auto-retro summaries** (one per `/auto-retro` run): `<retros_dir>/auto-retro-<datetime>.md` — same dir as the retros they reviewed. First-class retros from `/retro`'s and the statusline counter's perspective; the only file that treats them differently is `/auto-retro` itself, which skips them on subsequent runs to avoid a self-feeding loop.
- **Markers** (hook dedup): `~/.claude/retros/.captured-<session-id>` — always user-level, hidden, one per session. Internal bookkeeping; not user-facing.
- **Fork debug logs**: `/tmp/retro-fork-<session-id>.log`.

### gitignore vs commit (per project)

Project retros are written to `<project>/.claude/retros/`. Whether to commit them is a per-project call:

- **Gitignore** if the retros are personal/private notes ("I find this codebase confusing because…", candid agent self-critique). Add `/.claude/retros/` to the project's `.gitignore`.
- **Commit** if they're team-shared lessons (post-mortems, "why we made this weird choice"). Worth coordinating with teammates first — these are written by an AI agent in candid mode and can be sharper than typical team-facing prose.

The plugin **never** modifies your project's `.gitignore` automatically.

## Known design choices

- **One retro per session**, enforced by the marker-file dedup — within a session, only the first Stop event captures.
- **Project-scoped storage** — retros live with the code they're about. Other projects' retros are never visible from inside a project. `--global` opts into the user-level (no-project) bucket explicitly.
- **Parent never blocks** — the hook spawns the fork-resume in the background and exits immediately.
- **Fork inherits parent context** via `--resume` (so retros have real subjective signal, unlike a cold-start subagent).
- **Hooks fully disabled in the fork** via `--settings '{"disableAllHooks":true}'` — no recursion, no Warp notification per retro.

## Built with the help of itself

The first version of this plugin was built in a Claude Code session. The retros from that session-of-iteration are still at user-level (`~/.claude/retros/`, since the build session ran from `~/`). Topic: `claude-code-retro-system`. Run `/retro --global` from anywhere to see how the design evolved.
