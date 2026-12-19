#!/usr/bin/env bash
# harness/bin/learn.sh — record one lesson in harness/memory/lessons.md.
#   learn.sh "lesson"
#   learn.sh --tag testing "lesson"
#   learn.sh --global "lesson that applies to every project"
# A --global lesson is copied to the main harness the next time its sync runs.
# Recording a new lesson clears a "lesson due" left by a rollback or a REJECT.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
state_lock

scope="project"; tag="general"; text=""
while [ $# -gt 0 ]; do
  case "$1" in
    --global) scope="global"; shift;;
    --tag) tag="$(printf '%s' "${2:-general}" | tr -c 'A-Za-z0-9_-' '-')"; shift 2;;
    --) shift; text="${1:-}"; break;;
    -*) echo "learn.sh: unknown option $1" >&2; exit 1;;
    *) text="$1"; shift;;
  esac
done

# One line, no column separators inside the text.
text="$(printf '%s' "$text" | tr '\n\t\r' '   ' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//' -e 's/ | / \/ /g')"
[ -n "$text" ] || { echo 'usage: learn.sh [--global] [--tag TAG] "lesson"' >&2; exit 1; }

mkdir -p "$HARNESS_DIR/memory"
[ -f "$LESSONS" ] || printf '# Project lessons\n\n' > "$LESSONS"

if lesson_known "$text"; then
  echo "Already recorded; nothing added."
  [ -n "$(lesson_due)" ] && echo "A lesson is still due ($(lesson_due)). Record what is new about this failure."
  exit 0
fi
if old="$(lesson_retired "$text")"; then
  echo "This lesson was retired by curate.sh; nothing added:"
  echo "  $old"
  [ -n "$(lesson_due)" ] && echo "A lesson is still due ($(lesson_due))."
  exit 0
fi

id="$(next_lesson_id)"
printf -- '- %s | %s | %s | %s | %s\n' "$id" "$(today)" "$scope" "$tag" "$text" >> "$LESSONS"
log_event lesson "$id $scope"
score lesson "$id" "$scope"
due="$(lesson_due)"
if [ -n "$due" ]; then rm -f "$LESSON_DUE"; echo "Recorded $id ($scope). Lesson due for $due: cleared."
else echo "Recorded $id ($scope)."; fi
