---
name: capture-retro
description: Write a retrospective on the Claude Code session you just completed. Invoke after finishing a meaningful unit of work — a planning + implementation + verification cycle, a tricky debug, a refactor, or anything else that produced learnings. Skip for conversational turns, quick lookups, or trivial fixes.
---

You are writing a retrospective on the Claude Code session you just completed.

> **When invoked from the auto-retro Stop hook**: you are running in a forked, resumed copy of the parent session. The full parent transcript is loaded into your context — that is your source of truth for what happened, what surprised you, what dragged. Derive the topic slug, branch, CWD, duration, key files, and observations directly from the conversation. No metadata is passed as args.
>
> **When invoked manually** (user typed `/capture-retro`): write the retro for the work just completed in this same session.

## Step 1 — Pick a Topic slug

Choose a short kebab-case identifier (3-5 words) for the body of work this session contributed to. Examples: `auth-refactor-token-rotation`, `snowflake-pipeline-migration`, `openrct2-ride-pricing`, `claude-code-retro-system`.

The Topic slug is what links related retros across sessions, so prefer reusing an existing one if it applies. Briefly check the retros dir (computed in Step 2) for recent retros from this same project — if one matches the current work, reuse its Topic slug verbatim.

## Step 2 — Compute the file path

Retros are **project-scoped** when the session is inside a git repo, and fall back to user-level otherwise. Run via Bash:

```bash
project_root=$(git rev-parse --show-toplevel 2>/dev/null)
if [ -n "$project_root" ]; then
  retro_dir="$project_root/.claude/retros"
else
  retro_dir="$HOME/.claude/retros"
fi
mkdir -p "$retro_dir"
echo "$retro_dir/$(date +%Y-%m-%d-%H%M%S)-<topic-slug>.md"
```

Substitute your slug for `<topic-slug>`. The timestamp guarantees uniqueness even if you write multiple retros for the same topic in one day.

For the file header, also capture the human-readable datetime:

```bash
date +"%Y-%m-%d %H:%M"
```

## Step 3 — Capture metadata

- **Topic** — the slug from step 1.
- **Branch** — the current git branch (run `git rev-parse --abbrev-ref HEAD` if you are inside a git repo, otherwise leave empty).
- **CWD** — the working directory of the session.
- **Duration** — a rough estimate.
- **Key files** — the notable files this session touched.

## Step 4 — Capture observations

Write in **retro-meeting voice** — the kind of thing a dev would actually raise verbally at a retro. Brief, punchy, focused on what's worth flagging. **Not** comprehensive documentation. The reader of these is reviewing many retros at once via `/retro`; verbose entries get skimmed and lose impact.

The file has two parts: a short Context paragraph for orientation, then observation sections.

### Context (2–4 sentences)

Frame the session for someone who wasn't there. What was the work, at a high level? One short paragraph. Don't restate the diff or list every file — that's what `Key files` is for.

Example: *"Added a Clear All button to the sticky notes demo. Pill-style secondary control next to the existing + button, `window.confirm` for safety, wipes board and `localStorage` on yes."*

### Observation sections (each is optional; skip what doesn't apply)

1. **Learnings** — what did you learn that wasn't already in CLAUDE.md, your skills, or prior context?
2. **Dead ends** — what approaches did you try and abandon?
3. **Mental model corrections** — where was your initial mental model wrong?
4. **Conventions and decisions** — what patterns or decisions emerged that should persist?
5. **What would have helped at the start** — knowledge that would have shortened this session.
6. **Capability gaps** — what could you not verify, test, observe, or accomplish? For each, suggest a concrete unblock (local emulator, mock, wrapper script, MCP server, credentials provisioning, hook).

### Rules for observation bullets

- **One thought per bullet, 1–2 short sentences.** If you need a paragraph, it's not retro-meeting voice — it's documentation. Cut.
- **Lead with the punchy bit.** The thing worth flagging goes first; explanation is optional and rare.
- **Don't restate the diff.** "Added X, refactored Y" is the diff, not a retro. Skip it.
- **Don't explain implementation details a reader could see in the code.** "Used `board.innerHTML = ''` because that's the cleanest way to remove all children" — the code shows that. The retro voice is more like "wholesale wipe was simpler than threading element refs back through state". Or skip entirely.
- **Be specific about capability gaps.** "A local Snowflake schema query tool" is actionable; "better Snowflake tooling" is not.
- **A two-bullet retro is fine if that's the truth.** Better than a 200-word "comprehensive overview" that nobody re-reads.
- **You are the agent that did the work** — write from your own subjective signal of what surprised you, what dragged, what felt off. You don't need to re-read the transcript; you remember.
- **Do not** modify CLAUDE.md, memory files, skills, or any file other than the retro file.

## Step 5 — Write the file

File format (skip any section that doesn't apply):

```markdown
# Retro: <YYYY-MM-DD HH:MM>
Topic: <slug>
Branch: <branch or empty>
CWD: <cwd>
Duration: <estimate>
Key files: <comma-separated>

## Context
<2–4 sentences describing what the session was about, retro-meeting voice>

## Learnings
- <one short thought>
- <one short thought>

## Dead ends
- <one short thought>

## Mental model corrections
- <one short thought>

## Conventions and decisions
- <one short thought>

## What would have helped at the start
- <one short thought>

## Capability gaps
- Gap: <what you couldn't do>
  - Workaround: <what you did instead>
  - Suggested unblock: <concrete tooling/access/infra change>
```

Aim for a total file under ~250 words. If you find yourself padding to fill sections, you're writing documentation; cut back to retro-meeting voice.

Write the file with the Write tool. After it's on disk, return a single line: `Retro written: <retro-file-path>`. Nothing else.
