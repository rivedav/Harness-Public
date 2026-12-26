#!/usr/bin/env bash
# harness/init.sh — health check and session briefing. Run at the start of every session.
#   bash harness/init.sh            check the project, then print the briefing
#   bash harness/init.sh --brief    print the briefing only (no tests)
# Exit 0 = ready to work. Exit 1 = do not start; report the problem.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/bin/lib.sh";; *) . ./bin/lib.sh;; esac

BRIEF_ONLY="no"
[ "${1:-}" = "--brief" ] && BRIEF_ONLY="yes"

fail() { echo "NOT READY: $1"; log_event init_fail "$1"; exit 1; }

NAME="$(basename "$PROJECT_DIR")"
active_recover   # a stamp left by a crash is not another session
PREV_ACTIVE="$(active_minutes)"
VERSION="$(tr -d '\r\n' < "$HARNESS_DIR/VERSION" 2>/dev/null || echo unknown)"
echo "== Harness briefing: $NAME (harness $VERSION) =="
if [ -n "$PREV_ACTIVE" ] && [ "$PREV_ACTIVE" -lt "$ACTIVE_MINUTES" ]; then
  echo "NOTE: the harness was used here $PREV_ACTIVE minute(s) ago. If another AI session is working in this"
  echo "project, stop one of them: two sessions on one project overwrite each other."
fi

# 1. Required files
[ -f "$PROJECT_DIR/AGENTS.md" ] || fail "missing AGENTS.md in the project root"
for f in config.sh features.json progress/current.md progress/history.md memory/lessons.md; do
  [ -f "$HARNESS_DIR/$f" ] || fail "missing harness/$f"
done

# 2. Feature list is readable
msg="$(features_valid)" || fail "$msg"

# What a crash or a power cut left behind. Before the tests: they can take long, or stop this script.
rec="$(recovery_gitlocks; recovery_work)"
if [ -n "$rec" ]; then
  echo
  echo "-- RECOVERY --"
  echo "Work from an earlier session is not finished. Go on from here; do not start it again:"
  printf '%s\n' "$rec"
  echo "Left-over locks, or doubts about the state: bash harness/bin/doctor.sh --recover"
  echo
fi

# 3. Tests
HEALTH=""
if [ "$BRIEF_ONLY" = "yes" ]; then
  HEALTH="not checked (--brief)"
elif [ -z "$TEST_COMMAND" ]; then
  HEALTH="no test command set yet (set TEST_COMMAND in harness/config.sh)"
else
  out="$(HX_SLOT_WAIT=0 run_tests 2>&1)"; rc=$?   # a session start never waits for a test slot
  if [ $rc -eq 0 ]; then
    HEALTH="tests pass ($TEST_COMMAND)"
    sha="$(git_head)"; [ -n "$sha" ] && printf '%s %s\n' "$sha" "$(today)" > "$HARNESS_DIR/progress/.last_green"
  elif no_slot "$out" "$rc"; then
    HEALTH="not checked: every test slot ($TESTS_AT_ONCE), or a resource the tests need, is busy with other features' tests (team mode); their checks run the tests"
  elif [ "$KNOWN_RED" = "yes" ]; then
    HEALTH="WARNING tests fail, accepted by KNOWN_RED=yes ($TEST_COMMAND). Set KNOWN_RED=\"no\" once green."
  elif [ -n "$(feature_lines | grep '"status": "in_progress"' | head -n 1)" ]; then
    # Red tests in the middle of a feature are work to resume, not a broken project.
    printf '%s\n' "$out" | tail -n 20
    HEALTH="TESTS FAIL ($TEST_COMMAND, exit $rc) while a feature is in progress. Resume it and make them pass, or run: bash harness/bin/feature.sh rollback <id> \"reason\""
  else
    printf '%s\n' "$out" | tail -n 40
    fail "tests fail ($TEST_COMMAND, exit $rc). Do not start work on a broken project."
  fi
fi
echo "Health: $HEALTH"

# 4. Briefing: the same facts, in the same order, every session
echo
echo "-- Git --"
if git_ok; then
  changes="$(git -C "$PROJECT_DIR" status --short 2>/dev/null | wc -l | tr -d ' ')"
  head="$(git_head)"
  if [ -n "$head" ]; then short="$(printf '%s' "$head" | cut -c1-8)"; else short="(no commits yet)"; fi
  echo "branch $(git -C "$PROJECT_DIR" branch --show-current 2>/dev/null), HEAD $short, $changes uncommitted change(s)"
  [ "$changes" -gt 0 ] && git -C "$PROJECT_DIR" status --short | head -n 15
  if [ -f "$HARNESS_DIR/progress/.last_green" ]; then
    read -r lg_sha lg_date < "$HARNESS_DIR/progress/.last_green"
    echo "Last commit seen with passing tests: $(printf '%s' "$lg_sha" | cut -c1-8) ($lg_date)"
  fi
else
  echo "not a git repository (no checkpoints or rollback available)"
fi

echo
echo "-- Current work (harness/progress/current.md) --"
sed -e '1{/^# /d;}' "$CURRENT" | sed -e '/./,$!d'
for c in "$HARNESS_DIR"/progress/current_F*.md; do
  [ -f "$c" ] || continue
  echo; echo "-- Current work (harness/progress/$(basename "$c")) --"
  sed -e '1{/^# /d;}' "$c" | sed -e '/./,$!d'
done

due="$(lesson_due)"
if [ -n "$due" ]; then
  echo
  echo "-- LESSON DUE --"
  echo "$due: record what went wrong before anything else: bash harness/bin/learn.sh \"...\""
fi
if [ "${CLAUDECODE:-}" = "1" ] || [ -d "$PROJECT_DIR/.claude" ]; then
  miss=""
  rs="implementer reviewer arbiter"; [ "${PARALLEL:-1}" -gt 1 ] && rs="$rs scout documenter"   # PARALLEL=1 asks what 1.3.0 asked
  for r in $rs; do [ -f "$HARNESS_DIR/roles/$r.md" ] || continue; [ -f "$PROJECT_DIR/.claude/agents/$r.md" ] || miss="$miss $r"; done
  if [ -n "$miss" ]; then
    echo
    echo "-- SUB-AGENTS NOT REGISTERED --"
    echo "Claude Code has no sub-agent for the core role(s):$miss. Register them (models from the roles and config.sh):"
    echo "bash harness/bin/role.sh subagent --all"
  fi
fi
for d in "$HARNESS_DIR"/progress/dispute_*.md; do
  [ -f "$d" ] || continue
  i="$(basename "$d" .md)"; i="${i#dispute_}"
  if [ "$(dispute_status "$i")" = "open" ]; then
    echo; echo "-- DISPUTE OPEN --"
    echo "$i: harness/progress/dispute_$i.md waits for the arbiter's ruling, then: bash harness/bin/feature.sh ruling $i"
  fi
done
upg="$(upgrade_available)"
if [ -n "$upg" ]; then
  echo
  echo "-- UPGRADE AVAILABLE --"
  echo "Harness $upg is in the main harness (this project has $(tr -d '\r\n' < "$HARNESS_DIR/VERSION")). Tell the user: in the main"
  echo "harness, ask \"Upgrade the harness in $NAME\" after this session. Work can continue meanwhile."
fi
gchecks_vs_main
if [ $? -eq 1 ]; then
  echo
  echo "-- GLOBAL CHECKS DIFFER --"
  echo "harness/global-checks.tsv is not the main harness's copy. Tell the user: in the main harness, run sync-all (it"
  echo "upgrades this project once it is idle). Never edit the file here. Work can continue meanwhile."
fi
if tr -d '\r' < "$HARNESS_DIR/docs/architecture.md" 2>/dev/null | grep -q '^(Template\.'; then
  echo
  echo "-- KICKOFF NEEDED --"
  echo "harness/docs/architecture.md is still the template. Before the first feature, do the"
  echo "Kickoff in AGENTS.md: agree the stack and folder layout with the user, then write them there."
  ncat="$(catalog_lines "$GCATALOG" | wc -l | tr -d ' ')"
  [ "$ncat" -gt 0 ] && echo "Go through the $ncat requirement(s) other projects found necessary: bash harness/bin/catalog.sh pending"
fi
tofill=""
for f in infrastructure design domain conventions; do
  tr -d "\r" < "$HARNESS_DIR/docs/$f.md" 2>/dev/null | grep -q "^(Template\." && tofill="$tofill $f.md"
done
if [ -n "$tofill" ] && ! tr -d "\r" < "$HARNESS_DIR/docs/architecture.md" 2>/dev/null | grep -q "^(Template\."; then
  echo
  echo "-- DOCS TO FILL --"
  echo "Still templates in harness/docs/:$tofill. Fill them from the code and the user when a feature touches them."
fi
waiting="$(waiting_ids)"
if [ -n "$waiting" ]; then
  echo
  echo "-- WAITING ON USER --"
  for id in $waiting; do echo "$id: $(question_text "$id")"; done
  echo "Ask the user; record the answer with: bash harness/bin/feature.sh answer <id> \"...\""
fi

echo
echo "-- Features (harness/features.json) --"
echo "pending $(count_status pending), in progress $(count_status in_progress), done $(count_status done), waiting on user $(printf '%s' "$waiting" | grep -c . || true)"
next="$(next_ready)"
for aid in $(in_progress_ids); do
  w=""; has_wt "$aid" && w=" [code: $(wt_dir "$aid")]"
  echo "In progress: $aid $(feature_title "$(feature_by_id "$aid")") (failed test runs: $(attempts_since_start "$aid") of $MAX_ATTEMPTS)$w"
  h="$(over_budget "$aid")"
  [ -n "$h" ] && echo "OVER BUDGET: $aid started $h hour(s) ago (budget $FEATURE_BUDGET_HOURS). Ask the user whether to continue."
done
if [ "$PARALLEL" -gt 1 ]; then
  . "$HARNESS_DIR/bin/teamlib.sh"
  echo "Team mode: up to $PARALLEL features at once, each in its own worktree (feature.sh where <id>); $TESTS_AT_ONCE test run(s) at once; decisions: $DECIDE. Next step: bash harness/bin/batch.sh"
  _batch_rec
  if [ -n "$BREC_ID" ]; then _batch_tasks; echo "Open batch $BREC_ID: $REPLY (harness/progress/batch.md)"
  elif [ -f "$HARNESS_DIR/progress/batch.md" ]; then echo "Draft batch plan (not checked yet): harness/progress/batch.md"; fi
  token_tips
fi
for pf in "$HARNESS_DIR"/progress/parked_F*; do
  [ -f "$pf" ] || continue; pid="${pf##*/parked_}"
  if question_open "$pid"; then echo "Parked: $pid (waits on the user; it holds no seat)"
  else echo "Parked: $pid (answered; resume it: bash harness/bin/feature.sh start $pid)"; fi
done
if [ -n "$next" ]; then echo "Next pending: $(feature_id "$next") $(feature_title "$next")"; else echo "Next pending: none ready"; fi

total="$(lesson_lines "$LESSONS" | wc -l | tr -d ' ')"
echo
echo "-- Project lessons (last $BRIEF_LESSONS of $total; search: bash harness/bin/recall.sh <word>) --"
if [ "$total" -gt 0 ]; then lesson_lines "$LESSONS" | tail -n "$BRIEF_LESSONS"; else echo "(none yet)"; fi

gtotal="$(lesson_lines "$GLOBAL" | wc -l | tr -d ' ')"
echo
echo "-- Global lessons from the main harness (last $BRIEF_LESSONS of $gtotal) --"
if [ "$gtotal" -gt 0 ]; then lesson_lines "$GLOBAL" | tail -n "$BRIEF_LESSONS"; else echo "(none yet)"; fi

echo
echo "READY"
log_event init_ok "$HEALTH"
exit 0
