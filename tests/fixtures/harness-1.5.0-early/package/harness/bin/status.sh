#!/usr/bin/env bash
# harness/bin/status.sh — this project's state, read-only. For people and for a dashboard.
#   status.sh           short summary
#   status.sh --json    one JSON object (schema: harness/README.md, "Data for a dashboard")
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

NAME="$(basename "$PROJECT_DIR")"
NATIVE_DIR="$( (cd "$PROJECT_DIR" && { pwd -W 2>/dev/null || pwd; }) )"   # C:/... on Windows
VERSION="$(tr -d '\r\n' < "$HARNESS_DIR/VERSION" 2>/dev/null || echo unknown)"
due="$(lesson_due)"
kick="false"; tr -d '\r' < "$HARNESS_DIR/docs/architecture.md" 2>/dev/null | grep -q '^(Template\.' && kick="true"
act="$(active_minutes)"
cur="$(feature_lines | grep '"status": "in_progress"' | head -n 1)"
nxt="$(next_ready)"
. "$HARNESS_DIR/bin/teamlib.sh"
# Team mode: the open (checked) batch, else a draft plan; the parked features.
_batch_rec; TB_ID="$BREC_ID"; TB_CHECKED="true"
if [ -z "$TB_ID" ] && [ -f "$BATCH" ]; then _batch_id; TB_ID="$REPLY"; TB_CHECKED="false"; fi
TB_TASKS=""; [ -n "$TB_ID" ] && { _batch_tasks; TB_TASKS="$REPLY"; }
PARKED=""; for pf in "$HARNESS_DIR"/progress/parked_F*; do [ -f "$pf" ] && PARKED="$PARKED ${pf##*/parked_}"; done; PARKED="${PARKED# }"

if [ "${1:-}" != "--json" ]; then
  echo "$NAME (harness $VERSION)"
  echo "features: pending $(count_status pending), in progress $(count_status in_progress), done $(count_status done), waiting on user $(waiting_ids | wc -l | tr -d ' ')"
  for cid in $(in_progress_ids); do echo "in progress: $cid $(feature_title "$(feature_by_id "$cid")") (attempts $(attempts_since_start "$cid"))$(has_wt "$cid" && echo " [worktree]")"; done
  if team_on; then
    tl="team mode: up to $PARALLEL features at once, $TESTS_AT_ONCE test run(s) at once, decisions: $DECIDE"
    if [ -n "$TB_ID" ]; then [ "$TB_CHECKED" = "true" ] && tl="$tl; open batch $TB_ID ($TB_TASKS)" || tl="$tl; draft plan ${TB_ID:-} ($TB_TASKS), not checked"; fi
    echo "$tl"
  fi
  for id in $PARKED; do echo "parked: $id$(question_open "$id" && echo " (waits on the user)")"; done
  [ -n "$nxt" ] && echo "next: $(feature_id "$nxt") $(feature_title "$nxt")"
  for id in $(waiting_ids); do echo "waiting on user: $id — $(question_text "$id")"; done
  [ -n "$due" ] && echo "lesson due: $due"
  [ "$kick" = "true" ] && echo "kickoff needed"
  [ -n "$act" ] && echo "last harness activity: $act minute(s) ago"
  exit 0
fi

jnum() { [ -n "$1" ] && printf '%s' "$1" || printf 'null'; }
jint() { case "$1" in ""|*[!0-9]*) printf 'null';; *) printf '%s' "$1";; esac; }
jopt() { [ -n "$1" ] && json_str "$1" || printf 'null'; }
feat_obj() { # <line>
  local id; id="$(feature_id "$1")"
  printf '{"id": "%s", "status": "%s", "title": "%s", "after": [' "$id" "$(feature_state "$1")" "$(feature_title_raw "$1")"
  local first=1 d
  for d in $(feature_after "$1"); do [ $first -eq 1 ] || printf ', '; first=0; printf '"%s"' "$d"; done
  printf '], "waiting": %s}' "$(question_open "$id" && echo true || echo false)"
}

printf '{\n  "project": %s,\n  "path": %s,\n  "harness_version": %s,\n' "$(json_str "$NAME")" "$(json_str "$NATIVE_DIR")" "$(json_str "$VERSION")"
printf '  "test_command": %s,\n  "known_red": %s,\n' "$(jopt "$TEST_COMMAND")" "$([ "$KNOWN_RED" = "yes" ] && echo true || echo false)"
printf '  "counts": {"pending": %s, "in_progress": %s, "done": %s, "waiting": %s},\n' \
  "$(count_status pending)" "$(count_status in_progress)" "$(count_status done)" "$(waiting_ids | wc -l | tr -d ' ')"
if [ -n "$cur" ]; then
  cid="$(feature_id "$cur")"
  printf '  "current": {"id": "%s", "title": "%s", "attempts": %s, "max_attempts": %s, "hours": %s},\n' \
    "$cid" "$(feature_title_raw "$cur")" "$(attempts_since_start "$cid")" "$MAX_ATTEMPTS" "$(jnum "$(feature_hours "$cid")")"
else printf '  "current": null,\n'; fi
printf '  "in_progress": ['
first=1
for cid in $(in_progress_ids); do
  [ $first -eq 1 ] || printf ', '; first=0
  wtp=""; has_wt "$cid" && wtp="$(wt_dir "$cid")"
  printf '{"id": "%s", "title": "%s", "attempts": %s, "hours": %s, "worktree": %s}' "$cid" "$(feature_title_raw "$(feature_by_id "$cid")")" "$(attempts_since_start "$cid")" "$(jnum "$(feature_hours "$cid")")" "$(jopt "$wtp")"
done
printf '],\n  "parallel": %s,\n' "$PARALLEL"
printf '  "team": {"on": %s, "agents_at_once": %s, "tests_at_once": %s, "decide": %s, "min_parallel_fanout": %s, "serial_resources": [' "$(team_on && echo true || echo false)" "$(jint "$AGENTS_AT_ONCE")" "$(jint "$TESTS_AT_ONCE")" "$(json_str "$DECIDE")" "$(jint "$MIN_PARALLEL_FANOUT")"
first=1; _words "$SERIAL_RESOURCES"; sr="$REPLY"
while [ -n "$sr" ]; do [ $first -eq 1 ] || printf ', '; first=0; json_str "${sr%%"$NL"*}"; sr="${sr#*"$NL"}"; done
printf '], "batch": '
if [ -n "$TB_ID" ]; then
  printf '{"id": %s, "checked": %s, "tasks": [' "$(json_str "$TB_ID")" "$TB_CHECKED"
  first=1; for t in $TB_TASKS; do [ $first -eq 1 ] || printf ', '; first=0; printf '"%s"' "$t"; done
  printf ']}'
else printf 'null'; fi
printf ', "parked": ['
first=1; for t in $PARKED; do [ $first -eq 1 ] || printf ', '; first=0; printf '"%s"' "$t"; done
printf ']},\n'
if [ -n "$nxt" ]; then printf '  "next": {"id": "%s", "title": "%s"},\n' "$(feature_id "$nxt")" "$(feature_title_raw "$nxt")"
else printf '  "next": null,\n'; fi
printf '  "waiting": ['
first=1
for id in $(waiting_ids); do
  [ $first -eq 1 ] || printf ', '; first=0
  asked="$(tr -d '\r' < "$(question_file "$id")" | sed -n 's/^Asked: //p' | head -n 1)"
  printf '{"id": "%s", "question": %s, "asked": %s}' "$id" "$(json_str "$(question_text "$id")")" "$(jopt "$asked")"
done
printf '],\n'
printf '  "upgrade_available": %s,\n' "$(jopt "$(upgrade_available)")"
printf '  "lesson_due": %s,\n  "kickoff_needed": %s,\n  "active_minutes_ago": %s,\n' "$(jopt "$due")" "$kick" "$(jnum "$act")"
printf '  "lessons": %s,\n  "global_lessons": %s,\n  "catalog": %s,\n' \
  "$(lesson_lines "$LESSONS" | wc -l | tr -d ' ')" "$(lesson_lines "$GLOBAL" | wc -l | tr -d ' ')" "$(catalog_lines "$CATALOG" | wc -l | tr -d ' ')"
printf '  "features": [\n'
first=1
feature_lines | while IFS= read -r l; do
  [ $first -eq 1 ] || printf ',\n'; first=0
  printf '    '; feat_obj "$l"
done
printf '\n  ]\n}\n'
