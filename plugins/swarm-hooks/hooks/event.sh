#!/bin/sh
# Claude Code hook for every swarm session (plugins/manifest, _shared). It logs to .swarm/events.jsonl what a session
# may never report itself:
#   PermissionRequest (about to ask a person)  -> waiting with an ask id, answered on the dashboard (swarm permit)
#   Notification (a permission prompt or an MCP dialog: the session waits on a person)   -> waiting
#   Stop whose last message holds a swarm reply line (DONE|BLOCKED|PASS|FAIL|MERGED #id)  -> reply
#     (a DONE first has to pass the project's test command, when `swarm test-cmd` set one)
# The guard notifies you of each waiting event and hands both to an ended ORC-01, so a dialog or a reply the worker only
# printed no longer stalls the swarm. And it denies what no swarm session may do, even under bypassPermissions
# (PreToolUse): git push, sudo, rm -r on a path outside the project, and a file edit outside the project or a temp folder.
# SWARM_SESSION, the session's full name, comes from the env that worker_flags puts in --settings; without it (not a
# swarm session) the hook does nothing.
in=$(cat)
[ -n "${SWARM_SESSION:-}" ] || exit 0
root=${CLAUDE_PROJECT_DIR:-$PWD}
log=$root/.swarm/events.jsonl
swarm_log=$(dirname "$0")/../../../bin/swarm-log
deny() { echo "swarm-hooks: $1. Reply BLOCKED #<id> with the reason instead, and ORC-01 escalates." >&2; exit 2; }
# ponytail: word checks, not a shell parser; a path built from a variable or a glob, or a script that removes files,
# gets past them. The real fence is a VM or `swarm config sandbox 1`.
inside() { case ${1#/private} in "${root#/private}"|"${root#/private}"/*|/tmp/*|/var/folders/*) return 0 ;; esac; return 1; }
# resolve DIR WORD: the absolute path WORD names from DIR (~ and $HOME expanded, .. resolved), or nothing when its
# folder does not exist (then there is nothing to remove there).
resolve() { case $2 in ('~'*) p=$HOME${2#'~'} ;; ('$HOME'*) p=$HOME${2#'$HOME'} ;; (/*) p=$2 ;; (*) p=$1/$2 ;; esac
  if [ -d "$p" ]; then (cd "$p" && pwd -P); else d=$(cd "$(dirname "$p")" 2>/dev/null && pwd -P) && echo "$d/$(basename "$p")"; fi; }
case $(printf '%s' "$in" | jq -r '.hook_event_name // ""') in
  PreToolUse)
    case $(printf '%s' "$in" | jq -r '.tool_name // ""') in
      Bash)
        cmd=$(printf '%s' "$in" | jq -r '.tool_input.command // ""') s='(^|[;&|(`[:space:]])'
        ! printf '%s' "$cmd" | grep -qE "${s}git([[:space:]]+-[Cc][[:space:]]+[^[:space:]]+|[[:space:]]+-[^[:space:]]+)*[[:space:]]+push([[:space:]]|\$)" || deny "git push is outward-facing"
        ! printf '%s' "$cmd" | grep -qE "${s}sudo[[:space:]]" || deny "sudo is not for a swarm session"
        if printf '%s' "$cmd" | grep -qE "${s}rm[[:space:]]+(-[a-zA-Z]*[rR]|--recursive)"; then
          # Every path word, from the folder the command is in at that point (a cd moves it), must be in the project.
          cwd=$(printf '%s' "$in" | jq -r '.cwd // empty'); cwd=${cwd:-$root} prev=''; set -f
          for w in $(printf '%s' "$cmd" | tr ';&|()' '     '); do
            if [ "$prev" = cd ]; then cwd=$(resolve "$cwd" "$w") || cwd=/nonexistent
            else case $w in (-*|rm|cd|*=*) ;; (*) p=$(resolve "$cwd" "$w") && ! inside "$p" && deny "rm -r outside the project: $w" ;; esac; fi
            prev=$w
          done
        fi ;;
      Edit|Write|MultiEdit|NotebookEdit)
        f=$(printf '%s' "$in" | jq -r '.tool_input.file_path // .tool_input.notebook_path // ""')
        [ -z "$f" ] || inside "$f" || deny "a file outside the project: $f" ;;
    esac ;;
  PermissionRequest)
    # The session is about to ask a person (a computer-use access dialog, a command outside its permission mode). A
    # background session's prompt is only visible through `claude attach`, so put it where you look: log it as
    # `waiting` with an ask id, which the guard notifies you of and the dashboard shows with Approve and Deny, then wait
    # for your answer (`swarm permit`) and give it to Claude Code. Unanswered after SWARM_ASK_WAIT seconds (default 1500),
    # the normal prompt takes over.
    [ -f "$log" ] || exit 0
    ask=$(date +%s)-$$ asks=$root/.swarm/asks; mkdir -p "$asks"
    what=$(printf '%s' "$in" | jq -r '.tool_name as $t | .tool_input as $i | $t + (if $i.command then ": " + $i.command elif $i.apps then ": " + ($i.apps | join(", ")) + (if $i.reason then " (" + $i.reason + ")" else "" end) elif $i.file_path then ": " + $i.file_path else "" end)' | cut -c1-300)
    SWARM_LOG=$log "$swarm_log" "$SWARM_SESSION" waiting - "Asks you to allow $what" "$(jq -cn --arg a "$ask" --arg w "$what" '{ask: $a, kind: "permission", message: ("Allow " + $w + "? Approve or deny it on the dashboard.")}')"
    # While it waits, the Notification for the same prompt is not news; and answered in the session instead, Claude Code
    # stops this hook: close the ask then, so the dashboard does not keep offering it.
    echo "$SWARM_SESSION" > "$asks/$ask.pending"
    closed() { rm -f "$asks/$ask.pending" "$asks/$ask.answer"
      SWARM_LOG=$log "$swarm_log" "$SWARM_SESSION" permit - "$1" "$(jq -cn --arg a "$ask" '{ask: $a, timeout: true}')"; exit 0; }
    trap 'closed "Answered or ended in the session itself"' TERM HUP INT
    i=0 wait=${SWARM_ASK_WAIT:-1500}
    while [ $i -lt "$wait" ] && [ ! -f "$asks/$ask.answer" ]; do sleep 2; i=$((i + 2)); done
    case $(cat "$asks/$ask.answer" 2>/dev/null) in
      allow) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
      deny) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"The user denied this on the swarm dashboard. Do without it, or reply BLOCKED #<id> with what you need."}}}' ;;
      *) closed "Nobody answered on the dashboard: the session's own prompt is left" ;;
    esac
    rm -f "$asks/$ask.answer" "$asks/$ask.pending" ;;
  Notification)
    [ -f "$log" ] || exit 0
    ! grep -qsx "$SWARM_SESSION" "$root"/.swarm/asks/*.pending || exit 0
    SWARM_LOG=$log "$swarm_log" "$SWARM_SESSION" waiting - "Waiting on a person: $(printf '%s' "$in" | jq -r '.message // "needs input"')" \
      "$(printf '%s' "$in" | jq -c '{kind: .notification_type, message}')" ;;
  Stop)
    r=$(printf '%s' "$in" | jq -r '.last_assistant_message // ""' | grep -m1 -E '^(DONE|BLOCKED|PASS|FAIL|MERGED) #[0-9]+') || exit 0
    id=$(echo "$r" | sed -E 's/^[A-Z]+ #([0-9]+).*/\1/')
    # A DONE is not done while the project's tests fail (swarm test-cmd): run them in the task's worktree and send the
    # worker back with the failures. Claude Code ends the turn anyway after 8 blocks in a row without a tool call.
    cmd=$(awk '$1 == "test-cmd" { sub(/^[^ ]+ */, ""); print }' "$root/.swarm/config" 2>/dev/null)
    case $r in (DONE*) if [ -n "$cmd" ]; then
      d=$root/.claude/worktrees/task-$id; [ -d "$d" ] || d=$root
      out=$(cd "$d" && sh -c "$cmd" 2>&1) || {
        printf 'swarm-hooks: the project tests fail in %s (%s), so #%s is not done. Fix them, then reply DONE #%s again, or BLOCKED #%s with the reason. Last lines:\n%s\n' \
          "$d" "$cmd" "$id" "$id" "$id" "$(printf '%s' "$out" | tail -20)" >&2
        exit 2; }
    fi ;; esac
    [ -f "$log" ] || exit 0
    SWARM_LOG=$log "$swarm_log" "$SWARM_SESSION" reply "$id" "$r" "$(jq -cn --arg t "$r" '{text: $t}')" ;;
esac
exit 0
