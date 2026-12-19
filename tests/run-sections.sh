#!/usr/bin/env bash
# Run sections of tests/team-mode.sh side by side, each in its own scratch folder, and sum the results.
#   bash tests/run-sections.sh <scratch-folder> "4 10 24 32" [jobs]
# jobs: how many sections run at once (default: half the processors, at least 2, at most 12).
# Each section prints to <scratch>/s<N>.out; the summary lists the time and result of every section.
# It helps when processes start cheaply; where process creation slows down machine-wide (seen on one
# Windows Git Bash machine), sections at once are no faster than one after the other.
set -u
SCR="${1:-}"; LIST="${2:-}"
[ -n "$SCR" ] && [ -n "$LIST" ] || { echo 'usage: bash tests/run-sections.sh <scratch-folder> "<sections>" [jobs]' >&2; exit 2; }
HERE="$(cd "$(dirname "$0")" && pwd)"
n="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"; J="${3:-$(( n / 2 ))}"
case "$J" in ""|*[!0-9]*) echo "jobs must be a number" >&2; exit 2;; esac
[ "$J" -ge 2 ] || J=2; [ "$J" -le 12 ] || [ -n "${3:-}" ] || J=12
mkdir -p "$SCR"; SCR="$(cd "$SCR" && pwd)"
start=$(date +%s)
running() { jobs -rp | wc -l | tr -d ' '; }
for s in $LIST; do
  while [ "$(running)" -ge "$J" ]; do sleep 1; done
  ( t0=$(date +%s); bash "$HERE/team-mode.sh" "$SCR/s$s" "$s" > "$SCR/s$s.out" 2>&1; rc=$?
    echo "$rc $(( $(date +%s) - t0 ))" > "$SCR/s$s.rc" ) &
done
wait
P=0; F=0; bad=""
printf '%-8s %8s %8s %8s\n' section passed failed seconds
for s in $LIST; do
  line="$(grep -a '^Passed:' "$SCR/s$s.out" 2>/dev/null | tail -1)"
  p="$(echo "$line" | awk '{print $2}')"; f="$(echo "$line" | awk '{print $4}')"; secs="$(awk '{print $2}' "$SCR/s$s.rc" 2>/dev/null)"
  [ -n "$p" ] || { p=0; f=1; }
  P=$(( P + p )); F=$(( F + f ))
  printf '%-8s %8s %8s %8s\n' "$s" "$p" "$f" "${secs:-?}"
  [ "$f" -eq 0 ] || bad="$bad $s"
done
echo
echo "Passed: $P  Failed: $F  (wall clock $(( $(date +%s) - start ))s, $J at once)"
[ -z "$bad" ] || { echo "Failed sections:$bad"; for s in $bad; do grep -a '^FAIL' "$SCR/s$s.out" | sed "s/^/  [$s] /"; done; exit 1; }
