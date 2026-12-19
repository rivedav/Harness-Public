#!/usr/bin/env bash
# bin/learn.sh — add a lesson straight to the main brain.
#   learn.sh [--tag TAG] "lesson for every project"
# It reaches the projects the next time sync runs.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

tag="general"; text=""
while [ $# -gt 0 ]; do
  case "$1" in
    --tag) tag="$(printf '%s' "${2:-general}" | tr -c 'A-Za-z0-9_-' '-')"; shift 2;;
    -*) die "unknown option $1";;
    *) text="$1"; shift;;
  esac
done
text="$(printf '%s' "$text" | tr '\n\t\r' '   ' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//' -e 's/ | / \/ /g')"
[ -n "$text" ] || die 'usage: learn.sh [--tag TAG] "lesson"'

id="$(brain_add main "$tag" "$text")"
if [ -n "$id" ]; then
  main_event lesson "$id"
  echo "Recorded $id. Run sync to send it to the projects."
else
  echo "Already in the brain, or retired by curate; nothing added."
fi
