#!/usr/bin/env bash
# harness/bin/score.sh — is this project getting better? Counts per month, from recorded facts.
#   score.sh              the last 6 months
#   score.sh --months N
# Done and rolled back come from progress/history.md, lessons from memory/lessons.md (both
# complete). Reviews and refusals come from progress/scores.tsv, which starts with harness 1.1.0.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

MONTHS=6
[ "${1:-}" = "--months" ] && MONTHS="${2:-6}"
printf '%s' "$MONTHS" | grep -qE '^[0-9]+$' || { echo "score.sh: --months takes a number" >&2; exit 1; }

{
  # month <TAB> kind <TAB> id
  tr -d '\r' 2>/dev/null < "$HISTORY" | awk '/^- [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] F[0-9]/ {
      m = substr($0, 3, 7); id = $3; print m "\t" (index($0, " ROLLED BACK: ") ? "rollback" : "done") "\t" id }'
  # lessons recorded that month, including ones later retired by curate.sh
  lesson_lines "$LESSONS" | awk -F ' [|] ' '{ print substr($2, 1, 7) "\tlesson\t-" }'
  [ -f "$RETIRED" ] && tr -d '\r' < "$RETIRED" | grep -E '^- L[0-9]+ \| ' | awk -F ' [|] ' '{ print substr($4, 1, 7) "\tlesson\t-" }'
  [ -f "$SCORES" ] && tr -d '\r' < "$SCORES" | awk -F '\t' '$2 ~ /^(start|approve|reject|refused|done|escalate|stepup|batch_close)$/ { print substr($1, 1, 7) "\ts_" $2 "\t" $3 }'
} | awk -F '\t' -v months="$MONTHS" '
  { mon[$1] = 1; c[$1, $2]++
    if ($2 == "s_start")  { rej[$3] = 0; tracked[$3] = 1 }
    if ($2 == "s_reject") { rej[$3]++ }
    if ($2 == "s_done" && ($3 in tracked)) { c[$1, "tracked"]++; if (rej[$3] == 0) c[$1, "first"]++; delete tracked[$3] } }
  END {
    n = 0; for (m in mon) list[++n] = m
    for (i = 1; i <= n; i++) for (j = i + 1; j <= n; j++) if (list[j] < list[i]) { t = list[i]; list[i] = list[j]; list[j] = t }
    start = n - months + 1; if (start < 1) start = 1
    printf "%-8s %5s %9s %8s %8s %10s %8s %8s %8s %11s\n", "MONTH", "DONE", "ROLLBACK", "REJECTS", "REFUSED", "ESCALATED", "STEPUPS", "LESSONS", "BATCHES", "FIRST-PASS"
    for (i = start; i <= n; i++) { m = list[i]
      fp = (c[m, "tracked"] > 0) ? sprintf("%d%%", 100 * c[m, "first"] / c[m, "tracked"]) : "-"
      printf "%-8s %5d %9d %8d %8d %10d %8d %8d %8d %11s\n", m, c[m, "done"], c[m, "rollback"], c[m, "s_reject"], c[m, "s_refused"], c[m, "s_escalate"], c[m, "s_stepup"], c[m, "lesson"], c[m, "s_batch_close"], fp }
    if (n == 0) print "(nothing recorded yet)"
  }'
echo
echo "DONE/ROLLBACK: features finished or abandoned. REJECTS: reviewer verdicts. REFUSED: 'done' refused"
echo "(tests red, no APPROVE, no docs record, lesson due). ESCALATED: stuck features handed to the user
(attempt limit or no progress). LESSONS: recorded that month, retired ones included.
FIRST-PASS: features done without any REJECT. STEPUPS (team mode): moves to a stronger model
(feature.sh stepup, or the attempt limit; a REJECT also raises it). BATCHES: team batches closed."
echo "Getting better looks like: fewer rollbacks, rejects and refusals; first-pass going up."

# Which layer keeps failing? Tagged rollbacks, rejects and escalations (harness 1.2.0 on).
if [ -f "$SCORES" ]; then
  layers="$(tr -d '\r' < "$SCORES" | awk -F '\t' '$2 ~ /^(rollback|reject|escalate)$/ && match($4, /layer=[a-z]+/) { c[substr($4, RSTART + 6, RLENGTH - 6)]++ }
    END { for (k in c) printf "%s %d  ", k, c[k] }')"
  echo
  echo "Failures by layer: ${layers:-(none tagged)}"
  echo "harness = missing context, tools or rules; loop = repeats or weak checks; graph = wrong order or dependencies."
fi
