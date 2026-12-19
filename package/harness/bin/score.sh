#!/usr/bin/env bash
# harness/bin/score.sh — is this project getting better? Counts per month, from recorded facts.
#   score.sh              the last 6 months
#   score.sh --months N
#   score.sh --time [--months N] [--short]   where the time went (progress/timing.tsv, harness 1.7.0)
# Done and rolled back come from progress/history.md, lessons from memory/lessons.md (both
# complete). Reviews and refusals come from progress/scores.tsv, which starts with harness 1.1.0.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)

MONTHS=6

# score.sh --time — test runs, approved checks, serial runs with their queue wait, and the gap from the
# implementer's report to the review verdict, per kind; then the five features that used the most time.
if [ "${1:-}" = "--time" ]; then
  shift; short="no"
  while [ $# -gt 0 ]; do case "$1" in --months) MONTHS="${2:-}"; shift 2;; --short) short="yes"; shift;; *) echo "usage: score.sh --time [--months N] [--short]" >&2; exit 1;; esac; done
  case "$MONTHS" in ""|*[!0-9]*) echo "score.sh: --months takes a number" >&2; exit 1;; esac
  if [ ! -s "$TIMING" ]; then
    [ "$short" = yes ] && echo "Time: nothing measured yet (harness 1.7.0 records it)" || echo "Nothing measured yet: progress/timing.tsv is written by the test runs, checks, serial runs and reviews of harness 1.7.0."
    exit 0
  fi
  y="$(date +%Y)"; m="$(date +%m)"; m=$(( 10#$m - MONTHS + 1 )); while [ "$m" -le 0 ]; do m=$(( m + 12 )); y=$(( y - 1 )); done
  from="$(printf '%04d-%02d' "$y" "$m")"
  tr -d '\r' < "$TIMING" | LC_ALL=C awk -F '\t' -v from="$from" -v short="$short" -v months="$MONTHS" '
    substr($1, 1, 7) < from || NF < 6 { next }
    { k = $2; n[k]++; run[k] += $4; wait[k] += $5; if ($4 > mx[k]) mx[k] = $4
      if ($6 == 75) ns[k]++; else if ($6 != 0) bad[k]++
      if (k != "review_gap") { ft[$3] += $4 + $5; if (k ~ /^serial:/ || k ~ /^(check|test|done|close|hook|quick)$/) tests += $4; waits += $5 }
      else gaps += $4 }
    END {
      if (short == "yes") {
        printf "Time (last %d months): tests and serial runs %.0f min, waiting for a slot or lane %.0f min, report-to-verdict gaps %.1f h\n", months, tests / 60, waits / 60, gaps / 3600
        exit }
      printf "Where the time went (last %d months; progress/timing.tsv)\n", months
      printf "%-22s %6s %7s %8s %9s %9s %10s %10s\n", "KIND", "RUNS", "FAILED", "NO-SLOT", "RUN-MIN", "WAIT-MIN", "AVG-RUN-S", "MAX-RUN-S"
      for (k in n) printf "%-22s %6d %7d %8d %9.1f %9.1f %10.0f %10d\n", k, n[k], bad[k], ns[k], run[k] / 60, wait[k] / 60, run[k] / n[k], mx[k] | "sort"
      close("sort")
      print ""
      print "Most time per feature or batch (runs and waits, review gaps left out):"
      c = 0; for (i in ft) c++
      if (c == 0) print "  (none)"
      for (i in ft) printf "  %-12s %8.1f min\n", i, ft[i] / 60 | "sort -k2 -rn | head -n 5"
      close("sort -k2 -rn | head -n 5")
      print ""
      print "check/test: feature.sh check and test; quick: QUICK_TEST_COMMAND; done and close: the full TEST_COMMAND before a merge;"
      print "hook: the stop hook; checks: harness/checks.tsv; serial:<name>: feature.sh serial, WAIT = the queue for the lane;"
      print "review_gap: from impl_<id>.md to the verdict (the time between two files, not the reviewer\x27s own time)."
      print "NO-SLOT: no test slot or lane came free in time (exit 75, not a failure)."
    }'
  exit 0
fi

# score.sh --batches [--json] — per closed team batch: mode, minutes, review and fix rounds, escaped
# defects, tokens; then one comparison row per mode. From progress/scores.tsv only.
if [ "${1:-}" = "--batches" ] || [ "${2:-}" = "--batches" ]; then
  fmt="text"
  for a in "$@"; do case "$a" in --batches) ;; --json) fmt="json";; *) echo "usage: score.sh --batches [--json]" >&2; exit 1;; esac; done
  { [ -f "$SCORES" ] && tr -d '\r' < "$SCORES"; true; } | LC_ALL=C awk -F '\t' -v fmt="$fmt" '
    function ep(s,   y, m, d) {   # ISO time (YYYY-MM-DDTHH:MM:SSZ) -> seconds; only differences are used
      if (s !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]/) return -1
      y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
      if (m <= 2) { y--; m += 9 } else m -= 3
      return ((365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * m + 2) / 5) + d) * 86400 \
              + substr(s, 12, 2) * 3600 + substr(s, 15, 2) * 60 + substr(s, 18, 2))
    }
    function kv(s, k,   r) { r = " " s " "; if (match(r, " " k "=[^ ]+")) return substr(r, RSTART + length(k) + 2, RLENGTH - length(k) - 2); return "" }
    function addtasks(b, s,   n, i, w) {   # the F ids of a detail, before any key=value
      sub(/ (mode|at)=.*$/, "", s); n = split(s, w, /[ ,:]+/)
      for (i = 1; i <= n; i++) if (w[i] ~ /^F[0-9]+$/ && index(T[b], " " w[i] " ") == 0) T[b] = T[b] w[i] " "
    }
    $3 !~ /^[A-Za-z0-9_.\/-]+$/ { next }
    { ne++; K[ne] = $2; I[ne] = $3; D[ne] = $4; DT[ne] = $1 }
    $2 == "batch_check" {
      b = $3; if (!(b in open)) { open[b] = 1; T[b] = " "; M[b] = ""; A[b] = "" }
      addtasks(b, $4); md = kv($4, "mode"); if (md != "") M[b] = md
      at = kv($4, "at"); if (A[b] == "" && at != "") A[b] = at
    }
    $2 == "batch_close" {
      b = $3; if (!(b in open)) { T[b] = " "; M[b] = ""; A[b] = "" }
      addtasks(b, $4); nb++; BID[nb] = b; BT[nb] = T[b]
      md = M[b]; if (md !~ /^[A-Za-z0-9_-]+$/) md = (md == "" ? "per_task (before 1.5)" : "unknown"); BM[nb] = md
      s = ep(A[b]); e = ep(kv($4, "at")); BMIN[nb] = (s >= 0 && e >= s) ? int((e - s) / 60 + 0.5) : "?"
      delete open[b]
    }
    END {
      for (k = 1; k <= nb; k++) {
        t = BT[k]; rv = 0; fx = 0; es = 0; tok = 0; delete seen; delete tt
        for (j = 1; j <= ne; j++) {
          if (index(t, " " I[j] " ") == 0) {
            if (K[j] == "final_check" && I[j] ~ ("pr-" BID[k] "$")) rv++   # the final check is one review
            continue
          }
          if (K[j] == "approve" || K[j] == "reject") {
            if (D[j] ~ /^combined: /) { key = DT[j] SUBSEP D[j]; if (key in seen) continue; seen[key] = 1 }
            rv++
          } else if (K[j] == "finding") fx++
          else if (K[j] == "escaped") es++
          else if (K[j] == "usage") { n = kv(D[j], "tokens"); if (n ~ /^[0-9]+$/) { tok += n; tt[I[j]] = 1 } }
        }
        nt = 0; for (x in tt) nt++
        BR[k] = rv; BF[k] = fx; BE[k] = es; BK[k] = tok; BKT[k] = nt
        m = BM[k]; if (!(m in mb)) { nm++; ML[nm] = m }
        mb[m]++; mr[m] += rv; mf[m] += fx; me[m] += es; mk[m] += tok; mkt[m] += nt
        if (BMIN[k] != "?") { mmin[m] += BMIN[k]; mminn[m]++ }
      }
      if (fmt == "json") {
        printf "{\n  \"batches\": ["
        for (k = 1; k <= nb; k++) {
          ts = BT[k]; gsub(/^ +| +$/, "", ts); gsub(/ +/, "\", \"", ts); ts = (ts == "" ? "" : "\"" ts "\"")
          printf "%s\n    {\"id\": \"%s\", \"mode\": \"%s\", \"tasks\": [%s], \"minutes\": %s, \"review_rounds\": %d, \"fix_rounds\": %d, \"escaped\": %d, \"tokens\": %s, \"tokens_tasks\": %d}", \
            (k > 1 ? "," : ""), BID[k], BM[k], ts, (BMIN[k] == "?" ? "null" : BMIN[k]), BR[k], BF[k], BE[k], (BKT[k] ? BK[k] : "null"), BKT[k]
        }
        printf "%s],\n  \"modes\": [", (nb ? "\n  " : "")
        for (i = 1; i <= nm; i++) { m = ML[i]
          printf "%s\n    {\"mode\": \"%s\", \"batches\": %d, \"avg_minutes\": %s, \"avg_review_rounds\": %.1f, \"avg_fix_rounds\": %.1f, \"escaped_per_batch\": %.2f, \"tokens_per_task\": %s, \"tokens_tasks\": %d}", \
            (i > 1 ? "," : ""), m, mb[m], (mminn[m] ? sprintf("%.1f", mmin[m] / mminn[m]) : "null"), mr[m] / mb[m], mf[m] / mb[m], me[m] / mb[m], \
            (mkt[m] ? sprintf("%d", mk[m] / mkt[m] + 0.5) : "null"), mkt[m]
        }
        printf "%s]\n}\n", (nm ? "\n  " : "")
        exit
      }
      if (nb == 0) { print "(no closed team batches recorded yet)"; exit }
      printf "%-8s %-22s %5s %7s %7s %5s %7s  %s\n", "BATCH", "MODE", "TASKS", "MINUTES", "REVIEWS", "FIXES", "ESCAPED", "TOKENS"
      for (k = 1; k <= nb; k++) {
        n = split(BT[k], w, " ")
        printf "%-8s %-22s %5d %7s %7d %5d %7d  %s\n", BID[k], BM[k], n, BMIN[k], BR[k], BF[k], BE[k], (BKT[k] ? BK[k] " (" BKT[k] " tasks)" : "not reported")
      }
      print ""
      printf "%-22s %7s %7s %11s %9s %13s  %s\n", "MODE", "BATCHES", "AVG-MIN", "AVG-REVIEWS", "AVG-FIXES", "ESCAPED/BATCH", "TOKENS/TASK"
      for (i = 1; i <= nm; i++) { m = ML[i]
        printf "%-22s %7d %7s %11.1f %9.1f %13.2f  %s\n", m, mb[m], (mminn[m] ? sprintf("%.1f", mmin[m] / mminn[m]) : "?"), mr[m] / mb[m], mf[m] / mb[m], me[m] / mb[m], \
          (mkt[m] ? sprintf("%d (%d tasks)", mk[m] / mkt[m] + 0.5, mkt[m]) : "not reported")
      }
      print ""
      print "REVIEWS: reviewer verdicts on its tasks (a combined verdict counts once; a final check counts one)."
      print "FIXES: final-check findings. ESCAPED: defects found later (feature.sh add --fixes). TOKENS: only"
      print "where the AI tool reported them (feature.sh usage). MINUTES: batch check to batch close."
    }'
  exit 0
fi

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
