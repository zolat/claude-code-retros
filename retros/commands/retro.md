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

**Plan mode override:** when this skill is invoked under plan mode, the iterative "one pattern at a time" loop can't run — plan mode forbids mid-flow edits. Flatten the work into a single plan: walk every body of work upfront, draft each recommended change as a concrete diff inside the plan, and use one focused `AskUserQuestion` (or plain-text ask) to gather decisions across all of them at once. Exit plan mode, then apply in batch. Don't fight the mode by trying to iterate.

## Step 1 — Load and group

Retros are **project-scoped**. Determine the directory to scan:

```bash
# Project-scoped by default. User-level is opt-in via --global; never implicit.
project_root=$(git rev-parse --show-toplevel 2>/dev/null)
is_global=no
echo "$ARGUMENTS" | grep -q -- '--global' && is_global=yes

if [ -n "$project_root" ] && [ "$is_global" = "no" ]; then
  retro_dir="$project_root/.claude/retros"
  scope="project ($(basename "$project_root"))"
elif [ "$is_global" = "yes" ]; then
  retro_dir="$HOME/.claude/retros"
  scope="global (user-level)"
else
  # Not in a git repo AND no --global flag — abort with a clear message.
  echo "Retro: not inside a git repo. Pass --global to scope to ~/.claude/retros/, or cd into a project first." >&2
  exit 1
fi
```

State the scope you're using upfront ("Reviewing retros for project X" or "Reviewing user-level retros") so the user knows what bucket they're seeing.

You **never** scan another project's `.claude/retros/`. If the user wants to review across projects, they `cd` to that project and re-invoke. The silent fallback to user-level that earlier versions of this skill had is now an explicit abort — user-level scope only happens when the operator typed `--global`.

Read all `*.md` files in `$retro_dir` (non-recursive) that do NOT contain a `## Processed:` section. This includes both raw session retros (header `# Retro: …`, written by `/capture-retro`) and auto-retro summary files (header `# Auto-retro: …`, written by `/auto-retro`) — both are reviewable units in this queue.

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

**Auto-retro summary files** (`# Auto-retro: …`) are pre-aggregated. Treat each summary file as its own one-file body of work — don't try to group it with the raw retros it references (those have already been archived by the auto-retro run). When walking through patterns, the summary's `## Deferred for human review` section IS the pattern list — every item in it is something the auto-retro flagged as needing your judgment, with a diagnosis and a drafted change already attached.

## Step 3 — Diagnose and recommend

For each pattern or notable singleton, **you do the diagnostic work** — the user has no introspection into agent behaviour, so don't ask them to attribute it. Structure the turn as:

1. **State** the observation crisply: what it is, where it appeared, how often.
2. **Diagnose** with conviction. Enumerate the candidate causes you see, then identify which is load-bearing — and say why. Express a real opinion. Hedge only where you genuinely don't know, and hedge specifically ("the retros don't tell me whether the agent saw the deferred-tools list or just didn't look — both are consistent with the evidence").
3. **Recommend** a concrete action: which category (see Step 4), what specific change, drafted snippet/diff if applicable. Don't propose vague directions; propose the actual edit.
4. **Ask one focused question** in plain text — typically "want me to apply this?" or "any nuance to add before I do?". See the AskUserQuestion guidance below for when the structured form is appropriate.

The user's job is to validate, refine, or redirect — not to diagnose. If they push back on your diagnosis, that's signal you missed context; update and re-recommend.

**When the body of work is an auto-retro summary file**, skip your own diagnosis — the summary already has one per Deferred item. Read the item, present the suggested change as-is (the auto-retro already drafted it), and ask "want me to apply this?". If the user says yes, apply it. If they say no or want to modify, capture the reason in the Items-discussed-but-not-acted-on section. The summary's `## Auto-applied` section is informational only — already done in a prior auto-retro run, no action needed unless the user explicitly wants to review or revert one of those entries.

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
- **Memory entry** — long-term durable knowledge across conversations. Derive the target dir from the current `$PWD` (the harness auto-loads memory from this same path, so any other location leaks into the wrong context):

  ```bash
  memory_dir="$HOME/.claude/projects/$(pwd -P | sed 's|/|-|g')/memory"
  mkdir -p "$memory_dir"
  ```

  Write the entry as a separate file under `$memory_dir/` with proper frontmatter, then link it in `$memory_dir/MEMORY.md` per the auto-memory contract. **Never hardcode the memory dir.**
- **Skill update or new skill** (`~/.claude/skills/`) — propose patch or new skill file.
- **Hook / config / settings change** — `~/.claude/settings.json` or `~/.claude/hooks/`.
- **New slash command** — `~/.claude/commands/<name>.md`.
- **Tooling / infrastructure unblock** — local emulator, mock, wrapper script, MCP server, credentials/access provisioning, dev environment change. Some of these are human-only — describe what the user must do rather than attempting it.
- **No action** — worth noting, not worth acting on.

One action at a time. Always show the diff or change before applying.

## Step 5 — Mark processed and archive

For each reviewed retro:

1. If any bullet in this retro (typically a "Suggested unblock", a queued edit, or a "Capability gap" item) was actually addressed by an action taken in this review, append `(Applied YYYY-MM-DD)` to that bullet **in place** before writing the Processed section. Future reviewers reading the archive then see "already done" without re-deriving it; cross-retro reuse is caught by grepping the archive for `Applied:` markers before re-proposing the same unblock.

2. Append the Processed section to the file:

   ```markdown
   ## Processed: YYYY-MM-DD

   ### Actions taken
   - <action description with target file>

   ### Items discussed but not acted on
   - <description and reason>
   ```

   (If nothing was acted on, keep the "Items discussed but not acted on" section anyway — that's value capture for next time.)

3. Move the file into the `archive/` subdirectory of the retros dir:

   ```bash
   mkdir -p "$retro_dir/archive"
   mv "$retro_dir/<filename>" "$retro_dir/archive/"
   ```

   This keeps the active retros dir lean (only unprocessed entries) so `/retro` is fast to load and the statusline count reflects just the review backlog. Archived retros remain searchable via `rg` indefinitely; they're moved, not deleted.

The `*.md` glob in Step 1 doesn't recurse, so archived retros are automatically excluded from future `/retro` scans without needing extra filter logic.

## Step 6 — Summary

End with a brief recap: N retros reviewed, M actions taken across categories. One sentence per action.
