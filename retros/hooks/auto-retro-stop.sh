#!/bin/bash
# Claude Code Stop hook (v3 — fork-resume design).
# Spawns a backgrounded `claude -p --resume --fork-session ...` subprocess
# that inherits the parent session's full transcript and writes a retrospective.
# Parent session is never blocked. Plan: ~/.claude/plans/claude-code-retro-tranquil-wren.md

INPUT=$(cat)

# 1. Loop guard — mandatory.
STOP_HOOK_ACTIVE=$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false' 2>/dev/null)
if [ "$STOP_HOOK_ACTIVE" = "true" ]; then
    exit 0
fi

# 2. Transcript existence check (handles /clear-deletes-transcript and worktree CWD mismatch).
TRANSCRIPT_PATH=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty' 2>/dev/null)
if [ -z "$TRANSCRIPT_PATH" ] || [ ! -f "$TRANSCRIPT_PATH" ]; then
    exit 0
fi

# 3. Trivial-session skip: only one assistant message AND zero tool calls.
COUNTS=$(jq -rs '
  reduce .[] as $r ({asst: 0, tools: 0};
    if $r.type == "assistant" then
      .asst = (.asst + 1)
      | .tools = (.tools + ([$r.message.content[]? | select(.type == "tool_use")] | length))
    else . end
  ) | "\(.asst) \(.tools)"
' "$TRANSCRIPT_PATH" 2>/dev/null)

if [ -z "$COUNTS" ]; then
    # jq parse failure — can't determine session size, skip retro to be safe.
    exit 0
fi

read -r ASST_COUNT TOOL_COUNT <<< "$COUNTS"
ASST_COUNT=${ASST_COUNT:-0}
TOOL_COUNT=${TOOL_COUNT:-0}

if [ "$ASST_COUNT" -le 1 ] && [ "$TOOL_COUNT" -eq 0 ]; then
    exit 0
fi

# 4. Marker dedup — at most one retro per session.
SESSION_ID=$(printf '%s' "$INPUT" | jq -r '.session_id // empty' 2>/dev/null)
if [ -z "$SESSION_ID" ]; then
    # Without a session id we can't dedup or resume — skip to avoid runaway captures.
    exit 0
fi

MARKER="$HOME/.claude/retros/.captured-${SESSION_ID}"
if [ -e "$MARKER" ]; then
    exit 0
fi

# Claim the slot before spawning. If the fork crashes, the marker stays —
# the user can `rm` it to force a re-attempt.
mkdir -p "$HOME/.claude/retros"
touch "$MARKER"

# 5. Spawn the backgrounded fork-resume. The forked claude session loads the
#    parent's full transcript, invokes /capture-retro, writes the file, exits.
#    Notes:
#    - `--settings '{"disableAllHooks": true}'` suppresses ALL hooks in the fork
#      (this hook + Warp's notification hook + any other plugin hooks). Cleaner
#      than `--bare` (which rejects OAuth auth) and cleaner than an env-var
#      sentinel (which leaves Warp firing per retro).
#    - `--strict-mcp-config` with no `--mcp-config` skips MCP server discovery
#      entirely — fork doesn't need Telegram/Substant/etc., just Bash/Read/Write/
#      Glob/Grep. Faster startup, smaller surface area.
#    - `--fork-session` gives the forked claude a new session id so it doesn't
#      clobber the parent's transcript.
#    - `--` is required: --allowedTools is variadic and would otherwise consume
#      the prompt arg as another tool name (silent failure → "No deferred tool
#      marker" error from the resume code path).
LOG="/tmp/retro-fork-${SESSION_ID}.log"

nohup claude -p \
    --resume "$SESSION_ID" \
    --fork-session \
    --settings '{"disableAllHooks": true}' \
    --strict-mcp-config \
    --permission-mode bypassPermissions \
    --allowedTools "Bash,Read,Write,Glob,Grep" \
    -- \
    "Invoke the capture-retro skill to write a retrospective for the session you just resumed. The parent session id is ${SESSION_ID} — use this exact value for the Session field in the retro header. Derive everything else (topic slug, branch, CWD, duration, key files, observations) from the conversation context. Skip sections that don't apply." \
    > "$LOG" 2>&1 &

# Detach the background job so it survives the hook's exit.
disown 2>/dev/null || true

exit 0
