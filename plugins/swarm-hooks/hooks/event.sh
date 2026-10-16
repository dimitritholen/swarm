#!/bin/sh
# Claude Code hook for every swarm session (plugins/manifest, _shared). It logs to .swarm/events.jsonl what a session
# may never report itself:
#   Notification (a permission prompt or an MCP dialog: the session waits on a person)   -> waiting
#   Stop whose last message holds a swarm reply line (DONE|BLOCKED|PASS|FAIL|MERGED #id)  -> reply
# The guard notifies you of each waiting event and hands both to an ended ORC-01, so a dialog or a reply the worker only
# printed no longer stalls the swarm. SWARM_SESSION, the session's full name, comes from the env that worker_flags puts
# in --settings; without it (not a swarm session) or without a log, the hook does nothing. It never blocks the session.
in=$(cat)
[ -n "${SWARM_SESSION:-}" ] || exit 0
log=${CLAUDE_PROJECT_DIR:-$PWD}/.swarm/events.jsonl
[ -f "$log" ] || exit 0
swarm_log=$(dirname "$0")/../../../bin/swarm-log
case $(printf '%s' "$in" | jq -r '.hook_event_name // ""') in
  Notification)
    SWARM_LOG=$log "$swarm_log" "$SWARM_SESSION" waiting - "Waiting on a person: $(printf '%s' "$in" | jq -r '.message // "needs input"')" \
      "$(printf '%s' "$in" | jq -c '{kind: .notification_type, message}')" ;;
  Stop)
    r=$(printf '%s' "$in" | jq -r '.last_assistant_message // ""' | grep -m1 -E '^(DONE|BLOCKED|PASS|FAIL|MERGED) #[0-9]+') || exit 0
    SWARM_LOG=$log "$swarm_log" "$SWARM_SESSION" reply "$(echo "$r" | sed -E 's/^[A-Z]+ #([0-9]+).*/\1/')" "$r" "$(jq -cn --arg t "$r" '{text: $t}')" ;;
esac
exit 0
