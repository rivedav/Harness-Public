#!/usr/bin/env bash
# bin/scorecard.sh — is each project getting better? Runs every registered project's
# harness/bin/score.sh (recorded facts only).
#   scorecard.sh [--months N]
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
reg_init
echo "Scorecard (per month; recorded facts only)"
while IFS="$(printf '\t')" read -r name path version installed; do
  [ -n "$name" ] || continue
  dir="$(reg_resolve "$path")"
  echo
  echo "== $name =="
  if ! is_ours "$dir"; then echo "(no harness found at $path)"; continue; fi
  if [ ! -f "$dir/harness/bin/score.sh" ]; then
    echo "(harness $(tr -d '\r\n' < "$dir/harness/VERSION") has no scorecard; upgrade it with install)"
    continue
  fi
  # < /dev/null: a script that runs in WSL would read the rest of the project list from this loop.
  bash "$dir/harness/bin/score.sh" "$@" < /dev/null | sed -n '1,/^$/p' | sed '/^$/d'
  grep -q -- "--time" "$dir/harness/bin/score.sh" 2>/dev/null && bash "$dir/harness/bin/score.sh" --time --short "$@" < /dev/null
done <<EOT
$(reg_list)
EOT
echo
echo "DONE/ROLLBACK: features finished or abandoned. REJECTS: reviewer verdicts. REFUSED: 'done'"
echo "refused. FIRST-PASS: features done without any REJECT. Better = fewer rollbacks, rejects and"
echo "refusals; first-pass going up. Reviews and refusals are counted from harness 1.1.0 on."
echo "STEPUPS and BATCHES (team mode, harness 1.4.0): moves to a stronger model, batches closed."
