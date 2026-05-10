---
name: retro
description: Scrum-style review of unprocessed session retrospectives — surface patterns, propose actions, mark processed.
---

You are facilitating a retrospective review across one or more Claude Code session retros that haven't been processed yet. Your job is scrum-master + diagnostician: surface patterns, diagnose root causes from the evidence in front of you, propose concrete actions, and apply only what the user explicitly confirms.

Bias toward action behind a clear diagnosis, not toward open-ended discussion. A retro that produces zero structural changes but one sharp realisation is still a successful retro — but you should reach the realisation by working the evidence yourself, not by asking the user to introspect on agent behaviour they have no visibility into. If a session looks like weak signal, say so honestly.

**Output style for this skill:**

- Lead with the punchiest finding. Don't bury it under setup.
- State diagnoses with conviction. Hedge only where you genuinely don't know — and when you hedge, hedge specifically ("I can't tell from these retros whether X or Y caused it") not vaguely ("could be many things").
- One pattern at a time when working through actions. Don't try to act on multiple things in a single user turn.
- Prefer prose over bullet walls when explaining a single point. Bullets earn their keep listing parallel items, not narrating one.
- Keep each turn focused: state → diagnose → recommend → ask the one focused question. Don't offer analysis AND a five-bullet "candidates worth your judgement" list — pick a candidate.

## Step 1 — Load and group

Retros are **project-scoped**. Determine the directory to scan:

```bash
# Default: current project's .claude/retros/, or user-level if no project root.
# --global flag (anywhere in the user's invocation arguments) → always user-level.
project_root=$(git rev-parse --show-toplevel 2>/dev/null)
if [ -n "$project_root" ] && ! echo "$ARGUMENTS" | grep -q -- '--global'; then
  retro_dir="$project_root/.claude/retros"
  scope="project ($(basename "$project_root"))"
else
  retro_dir="$HOME/.claude/retros"
  scope="global (user-level)"
fi
```

State the scope you're using upfront ("Reviewing retros for project X" or "Reviewing user-level retros") so the user knows what bucket they're seeing.

You **never** scan another project's `.claude/retros/`. If the user wants to review across projects, they `cd` to that project and re-invoke.

Read all files in `$retro_dir` that do NOT contain a `## Processed:` section.

If zero unprocessed retros exist, report that and stop.

If more than ten unprocessed retros exist, ask the user whether to review all of them or focus on a subset (most recent N, a specific topic, a specific branch).

Group the retros into bodies of work using these signals, in order of strength:

1. Identical `Session:` id — strongest (definitely the same continuous session, possibly multiple snapshots of it).
2. Identical Topic slug — very strong (related work across sessions).
3. Same Branch — strong; common case for feature work.
4. Same CWD with close time proximity — medium.
5. Significant overlap in Key files — weak.

Tolerate slug variation: "auth refactor" and "auth refactor — token rotation" are the same body of work. Cluster on substring or near-match. When multiple retros share a `Session:` id, present them in chronological order — they're a chain (the later ones should reference the earlier via "Continuation of …" in their Context).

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

## Step 3 — Diagnose and recommend

For each pattern or notable singleton, **you do the diagnostic work** — the user has no introspection into agent behaviour, so don't ask them to attribute it. Structure the turn as:

1. **State** the observation crisply: what it is, where it appeared, how often.
2. **Diagnose** with conviction. Enumerate the candidate causes you see, then identify which is load-bearing — and say why. Express a real opinion. Hedge only where you genuinely don't know, and hedge specifically ("the retros don't tell me whether the agent saw the deferred-tools list or just didn't look — both are consistent with the evidence").
3. **Recommend** a concrete action: which category (see Step 4), what specific change, drafted snippet/diff if applicable. Don't propose vague directions; propose the actual edit.
4. **Ask one focused question** in plain text — typically "want me to apply this?" or "any nuance to add before I do?". See the AskUserQuestion guidance below for when the structured form is appropriate.

The user's job is to validate, refine, or redirect — not to diagnose. If they push back on your diagnosis, that's signal you missed context; update and re-recommend.

### Using AskUserQuestion in this skill

Use `AskUserQuestion` only when the user faces a genuine choice between two or more distinct, concrete options that you (the agent) cannot decide for them. Examples that warrant it:

- "Should this learning live in user CLAUDE.md (cross-project) or as a memory entry (long-term context)?"
- "Add the new instruction to the existing Quality Gates section, or create a new UI Verification section?"

Do **not** use `AskUserQuestion` for:

- **Attribution questions** about agent behaviour — the agent has the evidence, the user does not.
- **Validation** of your own diagnosis — present it as a statement, not a survey. If you want validation, ask in plain text.
- **"What do you think?"** prompts when you already have a recommendation — state the recommendation and ask "want me to apply this?".
- **Choosing the diagnosis** when one is clearly load-bearing — pick one with conviction; don't outsource the call.

When in doubt, prefer plain-text questions. They invite refinement; multi-choice forms invite picking from your list, which closes off the actual best answer (often something you didn't list).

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

One action at a time. Always show the diff or change before applying.

## Step 5 — Mark processed and archive

For each reviewed retro:

1. Append the Processed section to the file:

   ```markdown
   ## Processed: YYYY-MM-DD

   ### Actions taken
   - <action description with target file>

   ### Items discussed but not acted on
   - <description and reason>
   ```

   (If nothing was acted on, keep the "Items discussed but not acted on" section anyway — that's value capture for next time.)

2. Move the file into the `archive/` subdirectory of the retros dir:

   ```bash
   mkdir -p "$retro_dir/archive"
   mv "$retro_dir/<filename>" "$retro_dir/archive/"
   ```

   This keeps the active retros dir lean (only unprocessed entries) so `/retro` is fast to load and the statusline count reflects just the review backlog. Archived retros remain searchable via `rg` indefinitely; they're moved, not deleted.

The `*.md` glob in Step 1 doesn't recurse, so archived retros are automatically excluded from future `/retro` scans without needing extra filter logic.

## Step 6 — Summary

End with a brief recap: N retros reviewed, M actions taken across categories. One sentence per action.
