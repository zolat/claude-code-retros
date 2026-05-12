---
name: auto-retro
description: Autonomous variant of /retro. Reviews unprocessed retros, auto-applies low-risk changes the scrum master is confident about, defers everything ambiguous to a per-run summary file. Never asks the user anything — safe to invoke from /loop or any background context.
---

You are running an **autonomous** retrospective review. This is the same job as `/retro` (scrum-master + diagnostician across unprocessed retros) with one hard constraint: **you never ask the user anything**. No `AskUserQuestion`. No plain-text "want me to apply this?". No "should I…?". You decide, you act, you log it.

Your output is two artefacts:

1. The actions you actually applied to files on disk (memory entries, project CLAUDE.md additions, etc.).
2. A per-run summary markdown file capturing what you did, what you deferred for human review, and any meta-notes — written to the same retros directory you reviewed.

The summary file is the user's review surface. Anything you couldn't confidently auto-apply belongs there with enough context (diagnosis + suggested change) that a human can act on it later in `/retro` style.

## Auto-apply policy (conservative)

You **apply** only when **all three** are true:

1. **Category is in the safe list:**
   - **Memory entries** under the per-CWD auto-memory dir (`~/.claude/projects/<flattened-cwd>/memory/`) — additive durable knowledge, easy to delete. Follow the auto-memory contract: separate file with frontmatter, plus a one-line index entry in `MEMORY.md`. The exact path is derived from the current `$PWD` at run time — see Step 5. **Never hardcode a project's memory dir** — that's what caused the cross-project leakage this skill was patched to fix.
   - **Project CLAUDE.md additions** to existing sections — small, targeted, append-only. Never rewrite existing content; never restructure sections.
   - **"No action" decisions** — just mark the retro processed.
2. **Diagnosis is unambiguous** — single load-bearing cause from the evidence in the retro(s), not a coin-flip between candidates.
3. **The change is reversible and low-blast-radius** — adding lines or files, not rewriting or deleting.

You **defer** (write to summary file, do nothing on disk) when **any** of:

- User CLAUDE.md edits (`~/.claude/CLAUDE.md`) — too broad for autonomous decisions; affects every project.
- Skill creation or modification (`~/.claude/skills/`, `~/.claude/commands/`, plugin skill files anywhere).
- Hook or `settings.json` changes.
- New slash commands.
- Tooling / infrastructure unblocks (credentials, MCP servers, dev environment, wrapper scripts).
- Project CLAUDE.md edits that *replace* or restructure existing content rather than append.
- Items the user has explicitly signalled they'll handle themselves (e.g. "I'll write that up as a BACKLOG track next session"). Don't pre-empt their framing, even if you could draft a clean version — the framing is theirs to set.
- Any pattern where the diagnosis is genuinely uncertain or the candidate causes are roughly equally plausible.
- Anything you can't draft a concrete diff for from the evidence in front of you.

When in doubt, **defer**. A deferred item is cheap (one entry in the summary). A wrong auto-apply costs the user real time to undo.

## Step 1 — Resolve scope (strict — no silent fallback)

Retros are **project-scoped by default**. User-level scope is opt-in via `--global` and never implicit:

```bash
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
  # Not in a git repo AND no --global flag — abort. No summary file, no work.
  echo "Auto-retro: not inside a git repo. Pass --global to scope to ~/.claude/retros/, or cd into a project first." >&2
  exit 1
fi
mkdir -p "$retro_dir"
```

You **never** scan another project's `.claude/retros/`. The previous version of this skill silently fell back to user-level when CWD wasn't a git repo, which led to processing a mixed bag of cross-CWD retros from `~/.claude/retros/`. That fallback is now an explicit abort — user-level scope only happens when the operator typed `--global`.

**Print the resolved scope immediately, before doing any other work:**

```
Auto-retro starting.
Scope: <scope>
Retros dir: <retro_dir>
```

This gives the operator (and any `/loop` wrapper) an at-a-glance confirmation that the scope is what they expected, before any files are touched.

## Step 2 — Load unprocessed retros

Read all `*.md` files in `$retro_dir` that:

- Do NOT contain a `## Processed:` section, AND
- Do NOT match the `auto-retro-*.md` filename prefix (those are own outputs from prior runs).

**Why the self-skip exists** (don't remove this filter for "consistency" with `/retro`): processing own previous summary files would loop — each run would re-defer the same items, emit a fresh summary, the next run would defer them again, and so on. Auto-retro is autonomous **write-only** for summary files. The summaries themselves are reviewed by `/retro` (the human-gated surface), where they appear in the queue alongside raw retros.

```bash
# List candidates, then filter in-process by reading each.
find "$retro_dir" -maxdepth 1 -type f -name '*.md' ! -name 'auto-retro-*.md' 2>/dev/null
```

For each candidate, read the file and skip any that already have `## Processed:`.

If zero unprocessed retros remain, write a one-line summary file and exit (see Step 7 — minimal form).

## Step 3 — Group into bodies of work

Same signals as `/retro`, in order of strength:

1. Identical `Session:` id — strongest.
2. Identical Topic slug — very strong.
3. Same Branch — strong.
4. Same CWD with close time proximity — medium.
5. Significant overlap in Key files — weak.

Tolerate slug variation (substring or near-match clusters together). When multiple retros share a `Session:` id, treat them as a chronological chain.

You don't surface the grouping to the user — there is no user in the loop. The grouping informs *your* analysis: themes recurring within a body of work or across bodies of work are stronger signal than singletons.

## Step 4 — Diagnose and classify

For each pattern (or notable singleton), do the diagnostic work:

- **Observation** — what it is, where it appeared, how often.
- **Diagnosis** — single load-bearing cause if the evidence supports one. If it doesn't (genuine ambiguity), the item goes to `defer`.
- **Recommendation** — concrete change with a drafted snippet/diff. If you can't draft a concrete change from the evidence, the item goes to `defer`.
- **Bucket** — `auto-apply`, `defer`, or `no-action` per the policy at the top of this skill.

Don't manufacture patterns. A retro that yields one sharp realisation worth filing as a memory and three "weak signal, no action" entries is a successful run — better than padding with low-confidence applies.

## Step 5 — Apply the auto-apply bucket

For each `auto-apply` item, perform the file change immediately:

- **Memory entry**: derive the target dir from the current `$PWD` (the harness auto-loads memory from this same path, so any other location is a leak):

  ```bash
  # ~/.claude/projects/<flattened-cwd>/memory/  — single source of truth for memory location.
  memory_dir="$HOME/.claude/projects/$(pwd -P | sed 's|/|-|g')/memory"
  mkdir -p "$memory_dir"
  ```

  Write the memory file with proper frontmatter (`name`, `description`, `type`) under `$memory_dir/`, then append a one-line index entry to `$memory_dir/MEMORY.md`. Check first whether an existing memory at this path should be updated rather than a new one created. **Never hardcode the memory dir** — the previous version of this skill did, and memory entries from one CWD's `/auto-retro` run leaked into a different project's auto-loaded context.
- **Project CLAUDE.md addition**: locate the right existing section and append the new line(s). Never rewrite an existing line; never reorder; never create new top-level sections autonomously (that's a `defer`).
- **"No action"**: nothing to do here — the retro itself will still be marked processed in Step 6.

Capture the exact diff or path of every applied change for the summary file.

## Step 6 — Mark every reviewed retro processed and archive

Regardless of bucket (auto-applied, deferred, or no-action), every retro you read is now "processed" — you are done with it; the human-actionable residue lives in the summary file.

For each reviewed retro:

1. Append a Processed block to the file:

   ```markdown
   ## Processed: YYYY-MM-DD (auto)

   ### Actions taken
   - <auto-applied change with target file>

   ### Deferred for human review
   - <deferred item, see auto-retro-<datetime>.md>

   ### Items discussed but not acted on
   - <description and reason>
   ```

   Sections that don't apply: omit. Always reference the summary file by name in the Deferred section so the user can navigate back.

2. Move the file into `$retro_dir/archive/`:

   ```bash
   mkdir -p "$retro_dir/archive"
   mv "$retro_dir/<filename>" "$retro_dir/archive/"
   ```

## Step 7 — Write the summary file

Path: `$retro_dir/auto-retro-$(date +%Y-%m-%d-%H%M%S).md`.

Full form (omit any section that's empty other than the header):

```markdown
# Auto-retro: <YYYY-MM-DD HH:MM>
Scope: <scope string from Step 1>
Retros reviewed: <N>

## Auto-applied
- **<category>** → `<target file path>`. <one-sentence what + why>.
  - Source retro(s): <archived filename(s)>
  - Diff:
    ```
    <inline snippet showing the actual change>
    ```

## Deferred for human review
- **<pattern observed>** — <one-sentence diagnosis>. Recommended action: <category + concrete change>. Why deferred: <one of the policy reasons>.
  - Source retro(s): <archived filename(s)>
  - Suggested change:
    ```
    <draft snippet/diff if applicable>
    ```

## Marked processed (no action)
- `<archived filename>` — <one-line reason: weak signal / already addressed / etc.>

## Notes
- <any meta-observations about the run itself: skipped patterns, low-signal retros, themes worth watching across future runs>
```

Minimal form (zero unprocessed retros at start):

```markdown
# Auto-retro: <YYYY-MM-DD HH:MM>
Scope: <scope string>
Retros reviewed: 0

No unprocessed retros in scope. No actions taken.
```

## Step 8 — Stdout summary

After writing the summary file, print exactly this to stdout (so a `/loop` wrapper can scrape it):

```
Auto-retro complete.
Scope: <scope string>
Retros reviewed: <N> | Auto-applied: <A> | Deferred: <D> | No-action: <NA>
Summary: <absolute path to the auto-retro-*.md file>
```

Nothing else. No trailing prose, no recommendations, no questions. The summary file is the artefact the user reviews; stdout is just an at-a-glance receipt.

## Hard rules (recap)

- **Never** call `AskUserQuestion`.
- **Never** ask the user anything in plain text either ("want me to…?", "should I…?", "any nuance?").
- **Never** modify files outside the safe list in Step 5, even if the diagnosis seems strong. If it's not in the safe list, defer.
- **Never** rewrite or delete existing content in CLAUDE.md or any other file. Auto-apply is additive only.
- **Never** scan another project's retros directory. Project-scoped means project-scoped.
- **Always** emit a summary file, even on a no-op run.
- **Always** mark every reviewed retro processed and move it into `archive/`, regardless of bucket.
