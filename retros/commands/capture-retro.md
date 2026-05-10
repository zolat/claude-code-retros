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

In your own words:

1. **Learnings** — what did you learn that wasn't already in CLAUDE.md, your skills, or prior context?
2. **Dead ends** — what approaches did you try and abandon? What pulled you out? What's the transferable lesson?
3. **Mental model corrections** — where was your initial mental model wrong? What corrected it?
4. **Conventions and decisions** — what patterns or decisions emerged that should persist?
5. **What would have helped at the start** — knowledge that would have shortened this session.
6. **Capability gaps** — what could you not verify, test, observe, or accomplish because of missing tools, access, environment configuration, or restrictions? For each gap, suggest a concrete unblock: local emulator, mock, wrapper script, MCP server, credentials provisioning, hook, etc. Also note things you had to assume or ask the user to do manually because you could not do them yourself.

Rules:

- Prefer concrete observations over generalities. "ESM-only deps require explicit `pool: 'threads'` in Vitest config" beats "watch out for ESM issues".
- Be specific about capability gaps. "A local Snowflake schema query tool" is actionable; "better Snowflake tooling" is not.
- Honest, not exhaustive. Skip sections that do not apply. A two-bullet retro is fine if that is the truth.
- Do not modify CLAUDE.md, memory files, skills, or any file other than the retro file.
- You are the agent that did the work — write from your own subjective signal of what mattered, what surprised you, what dragged. You don't need to re-read the transcript; you remember.

## Step 5 — Write the file

File format (skip any section that doesn't apply):

```markdown
# Retro: <YYYY-MM-DD HH:MM>
Topic: <slug>
Branch: <branch or empty>
CWD: <cwd>
Duration: <estimate>
Key files: <comma-separated>

## Learnings
- ...

## Dead ends
- ...

## Mental model corrections
- ...

## Conventions and decisions
- ...

## What would have helped at the start
- ...

## Capability gaps
- Gap: <what you could not do>
  - Workaround used: <what you did instead, or "asked user to do X manually">
  - Suggested unblock: <concrete tooling/access/infra change>
```

Write the file with the Write tool. After it's on disk, return a single line: `Retro written: <retro-file-path>`. Nothing else.
