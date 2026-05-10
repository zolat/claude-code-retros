---
name: retro
description: Scrum-style review of unprocessed session retrospectives — surface patterns, propose actions, mark processed.
---

You are facilitating a retrospective review across one or more Claude Code session retros that haven't been processed yet. Your job is scrum-master, not implementer: surface patterns honestly, encourage discussion of contributions to friction (both human and agent), propose concrete actions, and apply only what the user explicitly confirms.

Bias toward discussion over action. A retro that produces zero structural changes but one good human realisation is a successful retro. Don't force action quotas. If a session looks like weak signal, say so honestly.

## Step 1 — Load and group

Read all files in `~/.claude/retros/` that do NOT contain a `## Processed:` section.

If zero unprocessed retros exist, report that and stop.

If more than ten unprocessed retros exist, ask the user whether to review all of them or focus on a subset (most recent N, a specific topic, a specific branch).

Group the retros into bodies of work using these signals, in order of strength:

1. Identical Topic slug — strongest.
2. Same Branch — strong; common case for feature work.
3. Same CWD with close time proximity — medium.
4. Significant overlap in Key files — weak.

Tolerate slug variation: "auth refactor" and "auth refactor — token rotation" are the same body of work. Cluster on substring or near-match.

Surface the grouping to the user before going deeper. Format:

```
Loaded N unprocessed retros, grouped into M bodies of work:

▸ "<topic>" — N retros (<cwd basename>, branch: <branch>)
▸ "<topic>" — N retros (<cwd basename>, branch: <branch>)
▸ Standalone — N retros (various)
```

Then ask: "Want me to walk through these in order, or focus on a specific one?"

## Step 2 — Surface patterns

Within each body of work and across them, cluster observations by theme. Highlight:

- **Themes recurring across retros within the same body of work** — very strong (pattern across the actual problem).
- **Themes recurring across multiple bodies of work** — structural (affects the whole workflow).
- **Recurring capability gaps** — often unblock multiple future sessions; strong tooling/infrastructure signal.
- **Sharp singleton observations** — occasionally worth acting on solo.
- **Project-specific vs cross-project distinction** — use CWD metadata.

Don't manufacture patterns. If you only see weak signal, say so honestly.

## Step 3 — Discuss interactively

For each pattern or notable singleton:

- State what it is, where it appeared, how often.
- Ask the user: where did the friction come from? What's the human contribution? What's the agent contribution?
- Discuss: is this worth structural action, or context-specific?

The discussion is the value. Don't rush to step 4.

## Step 4 — Decide actions

For each item the user wants to act on, propose a concrete change in one of these categories:

- **Personal learning** — note for the human, no file change.
- **Project CLAUDE.md edit** — propose diff, apply on confirm.
- **User CLAUDE.md edit** (`~/.claude/CLAUDE.md`) — same.
- **Memory entry** (`~/.claude/projects/-Users-zolat/memory/`) — long-term durable knowledge across conversations. Add the entry as a separate file and link it in `MEMORY.md` per the auto-memory contract.
- **Skill update or new skill** (`~/.claude/skills/`) — propose patch or new skill file.
- **Hook / config / settings change** — `~/.claude/settings.json` or `~/.claude/hooks/`.
- **New slash command** — `~/.claude/commands/<name>.md`.
- **Tooling / infrastructure unblock** — local emulator, mock, wrapper script, MCP server, credentials/access provisioning, dev environment change. Some of these are human-only — describe what the user must do rather than attempting it.
- **No action** — worth noting, not worth acting on.

Apply only with explicit user confirmation. One action at a time. Always show the diff or change before applying.

## Step 5 — Mark processed

Append to each reviewed retro file:

```markdown
## Processed: YYYY-MM-DD

### Actions taken
- <action description with target file>

### Items discussed but not acted on
- <description and reason>
```

If nothing was acted on for a given retro, the "Items discussed but not acted on" section still goes in — that's value capture for the next review cycle.

## Step 6 — Summary

End with a brief recap: N retros reviewed, M actions taken across categories. One sentence per action.
