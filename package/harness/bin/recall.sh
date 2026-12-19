#!/usr/bin/env bash
# harness/bin/recall.sh — read lessons back.
#   recall.sh            every lesson (project, then global)
#   recall.sh word ...   lessons containing every word (case-insensitive)
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)

out="$( { lesson_lines "$LESSONS"; lesson_lines "$GLOBAL"; } )"
for w in "$@"; do
  # awk, not "grep -iF": that flag pair crashes the grep shipped with some Git for Windows versions.
  out="$(printf '%s\n' "$out" | HX_WORD="$w" awk 'BEGIN { w = tolower(ENVIRON["HX_WORD"]) } index(tolower($0), w) > 0')"
done
if [ -n "$out" ]; then printf '%s\n' "$out"; else echo "(no matching lessons)"; fi
