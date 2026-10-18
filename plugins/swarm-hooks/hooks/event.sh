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
event=$(printf '%s' "$in" | jq -r '.hook_event_name // ""'); [ "${1:-}" != watch ] || event=Watch
root=${CLAUDE_PROJECT_DIR:-$PWD}
log=$root/.swarm/events.jsonl
swarm_log=$(dirname "$0")/../../../bin/swarm-log
deny() { echo "swarm-hooks: $1. Reply BLOCKED #<id> with the reason instead, and ORC-01 escalates." >&2; exit 2; }
# ponytail: word checks, not a shell parser; a path built from a variable or a glob, or a script that removes files,
# gets past them. The real fence is a VM or `swarm config sandbox 1`.
# The session's own scratch folder counts as inside: Claude Code gives a background session ~/.claude/jobs/<id>/tmp,
# named after the first 8 characters of its session id and given to it as $CLAUDE_JOB_DIR (which the hook inherits), and
# the session uses it for logs, mutants and helper scripts.
jd=${CLAUDE_JOB_DIR:-$HOME/.claude/jobs/$(printf '%s' "$in" | jq -r '.session_id // ""' | cut -c1-8)}; job=$jd/tmp
inside() { case ${1#/private} in "${root#/private}"|"${root#/private}"/*|/tmp/*|/var/folders/*|"$job"|"$job"/*) return 0 ;; esac; return 1; }
# resolve DIR WORD: the absolute path WORD names from DIR (~ and $HOME expanded, .. resolved), or nothing when its
# folder does not exist (then there is nothing to remove there).
resolve() { case $2 in ('~'*) p=$HOME${2#'~'} ;; ('$HOME'*) p=$HOME${2#'$HOME'} ;; ('$CLAUDE_JOB_DIR'*) p=$jd${2#'$CLAUDE_JOB_DIR'} ;; ('${CLAUDE_JOB_DIR}'*) p=$jd${2#'${CLAUDE_JOB_DIR}'} ;; (/*) p=$2 ;; (*) p=$1/$2 ;; esac
  if [ -d "$p" ]; then (cd "$p" && pwd -P); else d=$(cd "$(dirname "$p")" 2>/dev/null && pwd -P) && echo "$d/$(basename "$p")"; fi; }
# What of a Bash command runs, as opposed to text it carries: heredoc bodies and double-quoted strings go. A README
# written through `python3 <<'EOF'` that showed `npm install -g .` was asked as a machine-wide install, and a swarm-log
# summary saying "npm test 15/15" went through a heavy slot (the colq and tabq runs).
# ponytail: a command hidden in a double-quoted `sh -c "..."` is not seen either; single quotes stay, so sh -c '...' is.
code_of() { printf '%s\n' "$1" | awk '
  doc { t = $0; sub(/^\t+/, "", t); if (t == end) { doc = 0; print } ; next }
  { print; if (match($0, /<<-?[ \t]*[\047"]?[A-Za-z_][A-Za-z0-9_]*/)) { end = substr($0, RSTART, RLENGTH); sub(/^<<-?[ \t]*[\047"]?/, "", end); doc = 1 } }' |
  sed 's/"[^"]*"/""/g'; }
# Why a Bash command needs the user's own consent (a system setting, typing into another app, a machine-wide install), or
# nothing. An osascript is judged on its whole script, which sits in its quoted arguments.
consent() { c=$(code_of "$1")
  # Whether a global install goes into a prefix of its own, judged on the raw command: code_of empties quoted strings, so
  # in the varq run the tester's --prefix "$D" read as an empty prefix, and its scratch install waited on the user.
  own=0
  if printf '%s' "$1" | grep -qE -- '--prefix[= ]+[^[:space:]]' &&
     ! printf '%s' "$1" | grep -qE -- "--prefix[= ]+(\"\"|''|[\"']?(/usr|/opt|/Library|~/?([\"'[:space:]]|\$)|\\\$HOME/?([\"'[:space:]]|\$)))"; then own=1; fi
  if printf '%s' "$c" | grep -qE '(^|[;&|(`[:space:]])osascript'; then printf '%s' "$1" | awk '
  (/appearance preferences|dark mode|AppleInterfaceStyle|set [^\047]*preferences/ || /System Events"? to (shut down|restart|log out|sleep)/) { print "changes a macOS system setting"; exit }
  /System Events/ && /keystroke|key code/ { print "types into another app"; exit }'
  fi | grep . || printf '%s' "$c" | awk -v own=$own -v s="(^|[;&|(\`'[:space:]])" '
  $0 ~ s"(defaults[[:space:]]+(write|delete)|tccutil|launchctl|networksetup|pmset|scutil|systemsetup)([[:space:]]|$)" { print "changes a system setting"; exit }
  $0 ~ s"killall[[:space:]]+(Dock|Finder|SystemUIServer|ControlCenter)" { print "restarts a part of the desktop"; exit }
  $0 ~ s"(brew[[:space:]]+(install|uninstall|upgrade|reinstall|tap)|cargo[[:space:]]+install|gem[[:space:]]+install|pipx[[:space:]]+install)([[:space:]]|$)" { print "installs software for the whole machine"; exit }
  # A global install into a prefix of its own (a scratch folder, the project) leaves the machine alone: in the selq run
  # the tester checked a README install step with npm install -g . --prefix $CLAUDE_JOB_DIR/tmp/pfx. Under /usr, /opt
  # or /Library, at the home folder, or with no prefix, it does not.
  $0 ~ s"(npm|pnpm|yarn)[[:space:]].*(-g|--global)([[:space:]]|$)" && !own { print "installs software for the whole machine"; exit }
  $0 ~ s"pip3?[[:space:]]+install[[:space:]].*--user" { print "installs software for the whole machine"; exit }'; }
case $event in
  PreToolUse)
    case $(printf '%s' "$in" | jq -r '.tool_name // ""') in
      SendMessage)
        # A message to a session of this swarm that has ended resumes it with Claude Code's defaults, not the swarm's
        # settings: in the keyq run a builder came back with the user's own MCP servers, claude.ai connectors and
        # CLAUDE.md, 45k tokens more on every step and tools it must not have. swarm wake resumes it with them.
        to=$(printf '%s' "$in" | jq -r '.tool_input.to // ""' | sed 's/ \[[^]]*\]$//') p=${SWARM_SESSION%-*-*}
        case $to in "$p"-[A-Z]*-[0-9]*) ;; *) exit 0 ;; esac
        if [ -n "${SWARM_AGENTS:-}" ]; then live=$(cat "$SWARM_AGENTS"); else live=$(claude agents --json 2>/dev/null || echo '[]'); fi
        printf '%s' "$live" | jq -e --arg n "$to" 'any(.[]; .name == $n and .pid != null and .status != null)' >/dev/null 2>&1 && exit 0
        case $SWARM_SESSION in
          *-ORC-[0-9]*) r="$to has ended: a message would restart it without the swarm's settings. Run: swarm wake ${to#"$p"-} \"<your message>\"" ;;
          *) r="$to has ended: a message would restart it without the swarm's settings. Log your reply with swarm-log (reply, delivered, blocked, ...) and end your turn: the swarm guard wakes it with the log" ;;
        esac
        jq -cn --arg r "$r" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'; exit 0 ;;
      Bash)
        cmd=$(printf '%s' "$in" | jq -r '.tool_input.command // ""') s='(^|[;&|(`[:space:]])'
        ! printf '%s' "$cmd" | grep -qE "${s}git([[:space:]]+-[Cc][[:space:]]+[^[:space:]]+|[[:space:]]+-[^[:space:]]+)*[[:space:]]+push([[:space:]]|\$)" || deny "git push is outward-facing"
        ! printf '%s' "$cmd" | grep -qE "${s}sudo[[:space:]]" || deny "sudo is not for a swarm session"
        # A search of the whole disk or home folder: in the qixq run TST-01's find / ran out the 10-minute timeout of the heavy
        # slot its npm test put the command in, and the run stood still meanwhile.
        ! code_of "$cmd" | grep -qE "${s}find[[:space:]]+(/|~/?|\\\$HOME/?)([[:space:]]|\$)" ||
          deny "find / or find ~ searches the whole disk for minutes: search the project, your worktree or \$CLAUDE_JOB_DIR"
        # What needs the user's own consent (a system setting, software installed for the whole machine) is not refused
        # and not asked in chat: Claude Code is told to ask, so the request reaches the dashboard's Approve and Deny
        # (PermissionRequest below), and an approval is the permission system's, which no message can forge.
        why=$(consent "$cmd")
        [ -z "$why" ] || { jq -cn --arg r "This $why: the user decides, on the swarm dashboard." \
          '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'; exit 0; }
        # Builds, test suites and browser runs share the machine: each goes through one of its slots (swarm heavy,
        # swarm pw), with its parallelism capped, however the worker typed it. The Bash timeout goes to its maximum,
        # so the wait for a free slot never kills the build.
        case $cmd in (*"swarm heavy"*|*"swarm pw"*) ;; (*)
          # Words inside a double-quoted string are text, not a command: a swarm-log summary saying "npm test 15/15"
          # once sent a log line through a heavy slot.
          via=$(code_of "$cmd" | awk -v s="$s" '
            $0 ~ s"(npx[[:space:]]+)?playwright[[:space:]]+test" { print "pw"; exit }
            $0 ~ s"cargo[[:space:]]+(build|test|run|check|clippy|bench|tauri|nextest)([[:space:]]|$)" ||
            $0 ~ s"(npm|pnpm|yarn|bun)[[:space:]]+(run[[:space:]]+)?(build|test|e2e|tauri)([[:space:]]|$)" ||
            $0 ~ s"npx[[:space:]]+(tauri|vitest|jest|tsc|vite)([[:space:]]|$)" ||
            $0 ~ s"(go[[:space:]]+(build|test)|make|cmake[[:space:]]+--build|xcodebuild|swift[[:space:]]+(build|test)|gradle|\\./gradlew|mvn|pytest|tox)([[:space:]]|$)" ||
            $0 ~ s"([^[:space:]]*/)?(test|build)\\.sh([[:space:]]|$)" { print "heavy"; exit }')
          if [ -n "$via" ]; then
            sw=$(cd "$(dirname "$0")/../../../bin" && pwd)/swarm
            # The command goes in a script file in the session's scratch folder (gone when the session ends), not inline
            # in sh -c '...': Claude Code cannot check a quoted script with a heredoc for danger, and asked the user even
            # under bypassPermissions, so DEV-01 sat waiting in the nobq run.
            sd=${CLAUDE_JOB_DIR:-}/tmp; [ -n "${CLAUDE_JOB_DIR:-}" ] && mkdir -p "$sd" 2>/dev/null || sd=${TMPDIR:-/tmp}
            sf=$(mktemp "${sd%/}/swarm-$via.XXXXXX") && printf '%s\n' "$cmd" > "$sf" || exit 0
            printf '%s' "$in" | jq -c --arg sw "$sw" --arg via "$via" --arg f "$sf" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "allow",
              permissionDecisionReason: "runs in one of the machine'"'"'s \($via) slots",
              updatedInput: (.tool_input + {command: ($sw + " " + $via + " sh " + ($f | @sh)), timeout: 600000})}}'
            exit 0
          fi ;; esac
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
    # A request about the session's own scratch folder only (Claude Code guards everything under ~/.claude) needs no
    # person: every ~/.claude path it names must be in that folder.
    paths=$(printf '%s' "$in" | jq -r '[.tool_input | .. | strings] | join("\n")' | sed -e "s|\\\${CLAUDE_JOB_DIR}|$jd|g" -e "s|\\\$CLAUDE_JOB_DIR|$jd|g" | grep -oE "(~|\\$HOME|$HOME)/\.claude[^[:space:]\"';|&)]*" || true)
    { [ "$(printf '%s' "$in" | jq -r '.tool_name')" != Bash ] || [ -z "$(consent "$(printf '%s' "$in" | jq -r '.tool_input.command // ""')")" ]; } &&
    if [ -n "$paths" ] && ! printf '%s\n' "$paths" | sed -e "s|^~|$HOME|" -e "s|^\\$HOME|$HOME|" | grep -vqE "^$job(/|\$)"; then
      echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'; exit 0; fi
    ask=$(date +%s)-$$ asks=$root/.swarm/asks; mkdir -p "$asks"
    what=$(printf '%s' "$in" | jq -r '.tool_name as $t | .tool_input as $i | $t + (if $i.command then ": " + $i.command elif $i.apps then ": " + ($i.apps | join(", ")) + (if $i.reason then " (" + $i.reason + ")" else "" end) elif $i.file_path then ": " + $i.file_path else "" end)' | cut -c1-300)
    SWARM_LOG=$log "$swarm_log" "$SWARM_SESSION" waiting - "Asks you to allow $what" "$(jq -cn --arg a "$ask" --arg w "$what" '{ask: $a, kind: "permission", message: ("Allow " + $w + "? Approve or deny it on the dashboard.")}')"
    # While it waits, the Notification for the same prompt is not news; and answered in the session instead, Claude Code
    # stops this hook: close the ask then, so the dashboard does not keep offering it.
    echo "$SWARM_SESSION" > "$asks/$ask.pending"
    closed() { rm -f "$asks/$ask.pending" "$asks/$ask.answer"
      SWARM_LOG=$log "$swarm_log" "$SWARM_SESSION" ask_closed - "$1" "$(jq -cn --arg a "$ask" '{ask: $a}')"; exit 0; }
    trap 'closed "Answered or ended in the session itself"' TERM HUP INT
    i=0 wait=${SWARM_ASK_WAIT:-1500}
    while [ $i -lt "$wait" ] && [ ! -f "$asks/$ask.answer" ]; do sleep 2; i=$((i + 2)); done
    case $(cat "$asks/$ask.answer" 2>/dev/null) in
      allow) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
      deny) echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"The user denied this on the swarm dashboard. Do without it, or reply BLOCKED #<id> with what you need."}}}' ;;
      *) closed "Nobody answered on the dashboard: the session's own prompt is left" ;;
    esac
    rm -f "$asks/$ask.answer" "$asks/$ask.pending" ;;
  Watch)
    # ORC-01's inbox (an async Stop hook with asyncRewake, see hooks.json). An idle ORC-01 hears a worker's SendMessage
    # but nothing else: not your answer from the dashboard, not a reply a worker only printed, not a worker stuck on a
    # dialog, not a task the guard completed. This watcher wakes it the moment one lands in the log, or after
    # SWARM_WATCH_MAX seconds (default 1200) of quiet with a heartbeat to look for stalled workers. Exit 2 is the wake.
    # It stands down when ORC-01 starts a turn of its own (its transcript changes), when a newer watcher takes over,
    # and when the project closes or stops.
    case $SWARM_SESSION in (*-ORC-01) ;; (*) exit 0 ;; esac
    [ -f "$log" ] || exit 0
    me=$root/.swarm/orc-watch; echo $$ > "$me"; touch "$root/.swarm/chat-wakes"
    # What it has seen: the log up to its own last event. A line logged after that, even before this watcher started,
    # is news: counting from the watcher's start missed a `capacity` that landed a second earlier, and ORC-01 waited
    # 20 minutes for the heartbeat (rowq run). A line it did read in its turn costs at most one extra wake.
    tr=$(printf '%s' "$in" | jq -r '.transcript_path // ""'); stuck0=$(cat "$root/.swarm/stuck" 2>/dev/null)
    seen=$(grep -nF "\"actor\":\"$SWARM_SESSION\"" "$log" | tail -1 | cut -d: -f1); [ -n "$seen" ] || seen=$(wc -l < "$log")
    # A turn of its own shows as a new user entry in its transcript (a prompt, a message, a tool result); Claude Code
    # still writes the end of this turn after the hook starts, so the count is taken once that has settled.
    turns() { grep -c '"type":"user"' "$tr" 2>/dev/null || echo 0; }
    # Claude Code kills a hook at its timeout, silently: hooks.json gives this one 1500 s, and the 600 s default it had
    # before ended every watcher 10 minutes into a quiet spell, which left ORC-01 deaf (orc_stop "no inbox watcher").
    # So the quiet spell is wall-clock time (a slow jq over a long log stretched a counted one) and ends before that.
    sleep "${SWARM_WATCH_SETTLE:-4}"; t0=$(turns) max=${SWARM_WATCH_MAX:-1200} step=${SWARM_WATCH_STEP:-3}
    [ "$max" -le 1400 ] || max=1400; end=$(( $(date +%s) + max ))
    while [ "$(date +%s)" -lt "$end" ]; do
      sleep "$step"
      [ "$(cat "$me" 2>/dev/null)" = $$ ] || exit 0
      [ -z "$tr" ] || [ "$(turns)" = "$t0" ] || exit 0
      tail -n +"$((seen + 1))" "$log" | grep -qE '"type":"(project_close|stop)"' && exit 0
      new=$(tail -n +"$((seen + 1))" "$log" | jq -r --arg orc "$SWARM_SESSION" 'select(.actor != $orc and (.type | IN("reply", "waiting", "answer", "permit", "blocked", "delivered", "review_pass", "review_fail", "test_pass", "test_fail", "merged", "accept", "reject", "advice", "task_complete", "gate", "capacity")))
        | "- \(.ts[11:16]) \(.actor) \(.type)\(if .task then " #\(.task)" else "" end): \(if .type == "answer" then .data.answer // .summary else .data.text // .summary end)"' 2>/dev/null | tail -n 15)
      stuck=$(cat "$root/.swarm/stuck" 2>/dev/null)
      # The user's chat messages it has not answered yet (no `chat` event naming their id), however long ago they came:
      # one that arrived mid-turn is not lost. At most two wakes each, so an unanswered one cannot loop.
      chat=$(jq -sr --rawfile w "$root/.swarm/chat-wakes" '([.[] | select(.type == "chat") | .data.re]) as $done
        | ($w | split("\n") | group_by(.) | map({key: .[0], value: length}) | from_entries) as $n
        | .[] | select(.type == "user_message" and (.data.id as $i | ($done | index($i) | not) and (($n[$i] // 0) < 2)))
        | "- \(.data.id) (\(.ts[11:16])): \(.data.text)"' "$log" 2>/dev/null)
      if [ -n "$chat" ]; then
        printf '%s\n' "$chat" | sed -n 's/^- \(msg-[0-9]*\) .*/\1/p' >> "$root/.swarm/chat-wakes"
        printf 'The user wrote to you on the dashboard:\n%s\nAnswer each in Markdown, short and plain, through stdin: swarm chat <msg id> - <<'EOF' (your reply, then EOF on its own line), and act on it as their direction.\n' "$chat" >&2
        exit 2
      fi
      if [ -n "$new" ] || { [ -n "$stuck" ] && [ "$stuck" != "$stuck0" ]; }; then
        { echo "The swarm kit woke you: these came in while you were idle."
          [ -z "$new" ] || printf '%s\n' "$new"
          [ -z "$stuck" ] || [ "$stuck" = "$stuck0" ] || printf 'Workers that look stuck (waiting for input, or silent 15 minutes):\n%s\n' "$stuck"
          echo "Act on what is new (you may already have a SendMessage with the same reply), then go on with the plan."; } >&2
        exit 2
      fi
    done
    echo "The swarm kit woke you: $((max / 60)) quiet minutes. Check ListAgents, tasqx and the tail of .swarm/events.jsonl for stalled workers, nudge, wake or reassign them, and go on with the plan." >&2
    exit 2 ;;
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
