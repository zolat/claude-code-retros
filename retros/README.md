# retros

Auto-capture session retrospectives at the end of substantive Claude Code sessions; review and action them with `/retro`.

See the [repo-level README](../README.md) for what it does, how to install on a fresh machine, and the optional status-line snippet.

## Files in this plugin

- `commands/capture-retro.md` — the skill that writes a single retro file. Invoked automatically by the Stop hook (or manually via `/capture-retro`).
- `commands/retro.md` — the scrum-style review facilitator. Loads unprocessed retros, groups them, surfaces patterns, proposes actions.
- `commands/auto-retro.md` — autonomous variant of `/retro`. Auto-applies low-risk changes the scrum master is confident about, defers the rest to a per-run summary file. Never asks the user anything — safe to invoke from `/loop` or any background context. Summary files are themselves first-class retros: they land in the same `/retro` queue and the unprocessed-retros count alongside raw `/capture-retro` retros, where the human can review and apply (or reject) any deferred items.
- `hooks/auto-retro-stop.sh` — the Stop hook. Spawns the fork-resumed `claude -p ...` subprocess. Documented inline.
- `hooks/hooks.json` — registers the Stop hook with the harness.
- `.claude-plugin/plugin.json` — manifest.

## Why a fork-resume instead of a subagent?

Earlier iterations tried `Agent` (cold-start subagent) and CLAUDE.md-driven self-invocation. The Agent approach produced confused, content-free retros because the subagent has no parent context. The CLAUDE.md approach was reliable but lost the determinism of automatic capture. The fork-resume design — `claude --resume <parent-sid> --fork-session -p` — gives the forked retro session the parent's full transcript so it has real subjective signal, while running as a separate process so it doesn't pollute parent context. Best of both.
