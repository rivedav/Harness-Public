#!/usr/bin/env bash
# harness/hooks/stop_until_green.sh — Stop hook for Claude Code and Codex.
# Blocks the end of a turn while a feature is in progress and TEST_COMMAND fails.
#   allow: exit 0 with "{}" on stdout (Codex expects JSON from a Stop hook)
#   block: exit 2 with the reason on stderr (the contract both tools document)
# Loop guard: after STOP_HOOK_MAX_BLOCKS blocks in a row in one session it lets the turn end.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/../bin/lib.sh";; *) . ../bin/lib.sh;; esac   # first: it may move this hook to WSL (1.7.0)
payload="$(cat 2>/dev/null || true)"

allow() { printf '{}\n'; exit 0; }

[ -n "$TEST_COMMAND" ] || allow
[ "$KNOWN_RED" = "yes" ] && allow
# Only guard a feature that is being worked on; a question-and-answer turn is not tested.
cur="$(feature_lines | grep '"status": "in_progress"' | head -n 1)"
[ -n "$cur" ] || allow
# A feature that waits on the user's answer may stop: asking is the right move.
question_open "$(feature_id "$cur")" && allow

sid="$(printf '%s' "$payload" | tr '\n' ' ' | sed -nE 's/.*"session_id"[[:space:]]*:[[:space:]]*"([A-Za-z0-9_.-]+)".*/\1/p')"
counter="$HARNESS_DIR/progress/.stop_blocks_${sid:-nosession}"

out="$(HX_SLOT_WAIT=0 HX_TK=hook run_tests 2>&1)"; rc=$?
# Team mode: when every test slot is busy, other agents are testing; do not hold the turn.
case "$out" in *"$NO_SLOT_MSG"*) allow;; esac
if [ $rc -eq 0 ]; then
  rm -f "$counter"
  allow
fi

n="$(cat "$counter" 2>/dev/null || echo 0)"
n=$(( n + 1 ))
if [ "$n" -gt "$STOP_HOOK_MAX_BLOCKS" ]; then
  rm -f "$counter"
  log_event stop_gave_up "tests still failing after $STOP_HOOK_MAX_BLOCKS blocks"
  allow
fi
echo "$n" > "$counter"
log_event stop_blocked "block $n of $STOP_HOOK_MAX_BLOCKS, tests exit $rc"
{
  echo "Tests are not green ($TEST_COMMAND, exit $rc). Fix them before finishing (block $n of $STOP_HOOK_MAX_BLOCKS)."
  echo "If you cannot fix them, say so plainly and leave the feature in_progress."
  printf '%s\n' "$out" | tail -n 30
} >&2
exit 2
