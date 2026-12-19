#!/usr/bin/env bash
# harness/bin/lib.sh — shared helpers. Sourced by the other scripts; not run directly.

HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$(cd "$HARNESS_DIR/.." && pwd)"


# 1.3.0: a script run inside a feature's worktree (<main>/.worktrees/<id>, PARALLEL > 1) works on
# the main folder's harness state: one features.json, one progress/, one lock. Only code and docs
# live in the worktree. Any other git worktree is left alone (it is a project folder of its own).
if [ -z "${HX_IN_MAIN:-}" ] && [ -f "$PROJECT_DIR/.git" ]; then
  _id="$(basename "$PROJECT_DIR")"; _wts="$(dirname "$PROJECT_DIR")"; _main="$(dirname "$_wts")"
  if [ "$(basename "$_wts")" = ".worktrees" ] && [ -f "$_main/harness/progress/start_$_id" ]; then
    _self="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
    _rel="${_self#"$HARNESS_DIR"/}"
    if [ "$_rel" != "$_self" ] && [ -f "$_main/harness/$_rel" ]; then
      export HX_IN_MAIN=1 HX_FROM_WORKTREE="$PROJECT_DIR"
      exec bash "$_main/harness/$_rel" "$@"
    fi
  fi
fi

# Defaults; harness/config.sh overrides them.
TEST_COMMAND=""
LINT_COMMAND=""
BUILD_COMMAND=""
KNOWN_RED="no"
REQUIRE_REVIEW="yes"
STOP_HOOK_MAX_BLOCKS=3
BRIEF_LESSONS=15
SAFE_DELETE_DIRS="node_modules dist build out coverage target .next .turbo .cache __pycache__ .pytest_cache tmp"
# Added in 1.2.0 (an existing config.sh does not list them; these defaults apply until it does)
REQUIRE_DOCS="yes"        # done needs a docs record: feature.sh docs <id> updated|none ...
REQUIRE_ROLES="yes"       # done needs a roles record and a PASS report from each required added role
LOCK_WAIT=60              # seconds to wait for another agent's change to the harness state
ARBITER="yes"             # "yes" = technical disputes go to the arbiter role first; "no" = straight to the user
ARBITER_MODEL="opus"      # model of the arbiter sub-agent (Claude Code): sonnet, opus, haiku, fable, inherit or a claude-* id
ARBITER_EFFORT=""         # optional effort for the arbiter sub-agent: low, medium, high, xhigh, max (depends on the model)
MAX_ARBITRATIONS=2        # arbitrations per feature (since start); further disputes go to the user
PARALLEL=5                # features in progress at once; above 1 each feature gets its own git worktree and branch
WORKTREE_SETUP=""         # command run once in a new worktree (for example: npm ci); its failures are not attempts
COMMIT_AS="Harness AI <harness@localhost>"  # committer of the harness's own commits (PARALLEL > 1); the author stays you. "" = plain git
MAX_ATTEMPTS=5            # failing test runs (feature.sh check / done) before the feature escalates to the user
FEATURE_BUDGET_HOURS=24   # hours after start before the briefing warns OVER BUDGET (0 = off)
ACTIVE_MINUTES=30         # a harness action within this many minutes = a session is active
DOC_STALE_AFTER=5         # doctor warns when this many features were done since the docs last changed
# Added in 1.4.0: team mode (PARALLEL above 1)
AGENTS_AT_ONCE=12         # helpers the leader runs at the same time (a rule for the leader)
TESTS_AT_ONCE=3           # test runs at the same time across all features; the others wait for a slot
TEST_WAIT=1800            # seconds a test run waits for a free slot, then gives up (not an attempt)
SHARED=""                 # 1.4.0 only, still read: classify_shared sorts it into the two 1.5.0 settings below
HIGH_RISK=""              # paths that make a task high risk when its fence or its scout's Touches reach them
MODEL_LADDER="haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh"   # model:effort rungs, cheapest first
DECIDE="user"             # "advisor": technical questions go to the arbiter and loop limits step the model up first
DOC_PATHS="*.md docs/"    # what the documentation pass (batch.sh close) may commit
# Added in 1.5.0
MIN_PARALLEL_FANOUT=5     # target minimum of parallel helpers when that many separate units exist (a rule for the leader)
SHARED_FILES=""           # paths (a folder ends in /) two tasks of one batch may never both claim
SERIAL_RESOURCES=""       # names of things one command at a time may use: feature.sh serial
SERIAL_WAIT=1800          # seconds feature.sh serial waits for its turn
PROFILE=""                # the installer's profile, "" = none

if [ -f "$HARNESS_DIR/config.sh" ]; then
  # A config.sh without these two lines is an older project: it must not enter team mode unasked.
  PARALLEL=1; TESTS_AT_ONCE=1
  # Carriage returns are stripped so a config saved with Windows line endings still loads.
  eval "$(tr -d '\r' < "$HARNESS_DIR/config.sh")"
fi

# classify_shared — add each entry of SHARED (1.4.0) to SHARED_FILES when it is a path (has / or ., or
# a file or folder of that name exists), else to SERIAL_RESOURCES. An entry already in one of them stays there.
classify_shared() {
  local e nog="" IFS=$' \t\n' all
  case $- in *f*) nog=1;; esac; set -f
  for e in ${SHARED//,/ }; do
    all="$SHARED_FILES $SERIAL_RESOURCES"; all="${all//[,$'\t\n']/ }"
    case " $all " in *" $e "*) continue;; esac
    case "$e" in
      */*|*.*) SHARED_FILES="${SHARED_FILES:+$SHARED_FILES }$e";;
      *) if [ -e "$PROJECT_DIR/$e" ]; then SHARED_FILES="${SHARED_FILES:+$SHARED_FILES }$e"
         else SERIAL_RESOURCES="${SERIAL_RESOURCES:+$SERIAL_RESOURCES }$e"; fi;;
    esac
  done
  [ -n "$nog" ] || set +f
}
classify_shared

FEATURES="$HARNESS_DIR/features.json"
CURRENT="$HARNESS_DIR/progress/current.md"
HISTORY="$HARNESS_DIR/progress/history.md"
EVENTS="$HARNESS_DIR/progress/events.log"
LESSONS="$HARNESS_DIR/memory/lessons.md"
GLOBAL="$HARNESS_DIR/memory/global.md"

now()   { date -u +%Y-%m-%dT%H:%M:%SZ; }
today() { date +%Y-%m-%d; }

# log_event <event> [detail] — one tab-separated line per event. Also refreshes the heartbeat.
log_event() {
  mkdir -p "$HARNESS_DIR/progress" 2>/dev/null
  heartbeat
  printf '%s\t%s\t%s\n' "$(now)" "$1" "$(printf '%s' "${2:-}" | tr '\n\r\t' '   ')" >> "$EVENTS" 2>/dev/null || true
}

# norm <text> — lower case, single spaces; used to spot duplicate lessons.
norm() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -s '[:space:]' ' ' | sed -e 's/^ //' -e 's/ $//'
}

# run_tests [folder] — runs TEST_COMMAND there (default: the project root). With PARALLEL above 1
# it first takes one of TESTS_AT_ONCE test slots, waiting up to TEST_WAIT seconds (HX_SLOT_WAIT
# overrides; 0 = do not wait). No slot: prints NO_SLOT_MSG, exits 75 and runs nothing.
NO_SLOT_MSG="harness: no free test slot"
SERIAL_BUSY_MSG="(its runs go one at a time)"
run_tests() {
  ( if [ "${PARALLEL:-1}" -gt 1 ]; then
      _slot="$(test_slot "${HX_SLOT_WAIT:-$TEST_WAIT}")" || { echo "$NO_SLOT_MSG after ${HX_SLOT_WAIT:-$TEST_WAIT}s (TESTS_AT_ONCE=$TESTS_AT_ONCE runs at once). Not counted as an attempt; run it again." >&2; exit 75; }
      trap 'rm -rf "$_slot"' EXIT
    fi
    unset HX_IN_MAIN HX_FROM_WORKTREE   # a harness script the tests call in a worktree finds the main folder again
    cd "${1:-$PROJECT_DIR}" && eval "$TEST_COMMAND" )
}
# no_slot <output> <exit code> — the run failed only because no test slot, or no turn on a serial resource the
# tests use (feature.sh serial), came free in time: never a test failure.
no_slot() {
  [ "$2" -ne 0 ] || return 1
  case "$1" in *"$NO_SLOT_MSG"*|*"harness: no free "*"$SERIAL_BUSY_MSG"*) return 0;; esac; return 1
}
# slot_note — before a run: say so when every slot is held by a running process (the run will wait).
slot_note() {
  [ "${PARALLEL:-1}" -gt 1 ] && [ "${HX_SLOT_WAIT:-$TEST_WAIT}" -gt 0 ] 2>/dev/null || return 0
  local n=1 owner
  while [ "$n" -le "${TESTS_AT_ONCE:-1}" ]; do
    owner=""; [ -f "$HARNESS_DIR/progress/.testslot.$n/pid" ] && read -r owner < "$HARNESS_DIR/progress/.testslot.$n/pid"
    { [ -n "$owner" ] && kill -0 "$owner" 2>/dev/null; } || return 0
    n=$(( n + 1 ))
  done
  echo "All ${TESTS_AT_ONCE:-1} test slot(s) are busy with other runs: waiting up to ${HX_SLOT_WAIT:-$TEST_WAIT}s for one (not counted as an attempt) ..."
}
# test_slot <seconds> — take one of the TESTS_AT_ONCE test slots (progress/.testslot.<n>) and print its folder.
test_slot() { take_slot "$HARNESS_DIR/progress/.testslot" "${TESTS_AT_ONCE:-1}" "${1:-0}"; }
# serial_prefix <resource> — the slot prefix of a SERIAL_RESOURCES name (its lock is <prefix>.1).
serial_prefix() { echo "$HARNESS_DIR/progress/.serial.$1"; }
# take_slot <folder prefix> <count> <wait seconds> — take a free slot <prefix>.<n> (n up to count), write
# this script's pid in it and print the folder; 1 when none is free in time (0 = one try). Release: rm -rf it.
# A slot whose owner is gone, or that stays without a pid for 5 polls, is taken over. The guard
# <slot>.take lets one waiter at a time do that: it reads the owner again, then writes its own pid in place.
take_slot() {
  local w=0 n d owner again
  local empty stuck; empty=(); stuck=()   # per slot: polls in a row without a pid / with another waiter's guard
  mkdir -p "${1%/*}" 2>/dev/null
  while :; do
    n=1
    while [ "$n" -le "$2" ]; do
      d="$1.$n"
      if mkdir "$d" 2>/dev/null; then echo "$$" > "$d/pid"; echo "$d"; return 0; fi
      owner=""; { read -r owner < "$d/pid"; } 2>/dev/null
      if [ -n "$owner" ]; then empty[$n]=0; else empty[$n]=$(( ${empty[$n]:-0} + 1 )); fi
      if { [ -n "$owner" ] && ! kill -0 "$owner" 2>/dev/null; } || [ "${empty[$n]}" -gt 5 ]; then
        if mkdir "$d.take" 2>/dev/null; then
          [ -n "$owner" ] || sleep 1   # a slot made this very moment gets its pid meanwhile
          again=""; { read -r again < "$d/pid"; } 2>/dev/null
          if [ "$again" = "$owner" ] && { echo "$$" > "$d/pid"; } 2>/dev/null; then rmdir "$d.take" 2>/dev/null; echo "$d"; return 0; fi
          rmdir "$d.take" 2>/dev/null; stuck[$n]=0
        else   # another waiter is taking it over; a guard that stays was left by a killed one
          stuck[$n]=$(( ${stuck[$n]:-0} + 1 ))
          [ "${stuck[$n]}" -gt 5 ] && { rmdir "$d.take" 2>/dev/null; stuck[$n]=0; }
        fi
      else stuck[$n]=0; fi
      n=$(( n + 1 ))
    done
    [ "$w" -ge "${3:-0}" ] && return 1
    sleep 1; w=$(( w + 1 ))
  done
}

# ---- git (every helper is safe to call outside a repository) ----
git_ok()   { git -C "$PROJECT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; }
git_head() { git -C "$PROJECT_DIR" rev-parse --verify -q HEAD 2>/dev/null; }
# Uncommitted changes outside harness/ (the harness's own state files do not count).
git_dirty_outside_harness() { git -C "$PROJECT_DIR" status --porcelain -- . ':(exclude)harness' 2>/dev/null; }

# ---- features.json (one feature per line; edited only through feature.sh) ----
FEATURE_RE='^[[:space:]]*\{"id": "F[0-9]+", "status": "(pending|in_progress|done)", "title": "'

feature_lines() {
  [ -f "$FEATURES" ] || return 0
  tr -d '\r' < "$FEATURES" | grep -E "$FEATURE_RE" | sed -E -e 's/,[[:space:]]*$//' -e 's/^[[:space:]]+//'
}

features_valid() {
  local ids canon
  [ -f "$FEATURES" ] || { echo "Missing harness/features.json"; return 1; }
  ids=$(tr -d '\r' < "$FEATURES" | grep -o '"id"' | wc -l | tr -d ' ')
  canon=$(feature_lines | wc -l | tr -d ' ')
  if [ "$ids" != "$canon" ]; then
    echo "harness/features.json has $ids feature(s) but only $canon in the one-line format."
    echo "Fix it so each feature is on one line, as written by: bash harness/bin/feature.sh add"
    return 1
  fi
}

count_status() { feature_lines | grep -c "\"status\": \"$1\"" || true; }
feature_id()    { printf '%s' "$1" | sed -E 's/^\{"id": "(F[0-9]+)".*$/\1/'; }
feature_state() { printf '%s' "$1" | sed -E 's/^\{"id": "F[0-9]+", "status": "([a-z_]+)".*$/\1/'; }
feature_title() { printf '%s' "$1" | sed -E -e 's/^\{"id": "F[0-9]+", "status": "[a-z_]+", "title": "((\\.|[^"\\])*)".*$/\1/' -e 's/\\(.)/\1/g'; }
feature_by_id() { feature_lines | grep -F "{\"id\": \"$1\", " | head -n 1; }

# ---- lessons (memory/lessons.md and memory/global.md) ----
# Line format: - L0001 | 2026-01-31 | project|global | tag | text
lesson_lines() { [ -f "$1" ] && tr -d '\r' < "$1" | grep -E '^- [LG][0-9]+ \| ' || true; }
lesson_texts() { lesson_lines "$1" | sed -E 's/^- [LG][0-9]+ \| [^|]* \| [^|]* \| [^|]* \| //'; }
lesson_known() {
  local want; want="$(norm "$1")"
  { lesson_texts "$LESSONS"; lesson_texts "$GLOBAL"; } | tr '[:upper:]' '[:lower:]' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//' | grep -Fxq -- "$want"
}

# ---- learning loop (added in 1.1.0) ----
RETIRED="$HARNESS_DIR/memory/retired.md"      # lessons removed by curate.sh, kept for the record
SCORES="$HARNESS_DIR/progress/scores.tsv"     # committed; read by score.sh
LESSON_DUE="$HARNESS_DIR/progress/.lesson_due" # "<id> <reason>" while a lesson must be recorded

# score <event> <id> [detail] — one line per scored event; committed, unlike events.log.
score() {
  _SC_LOADED=""   # teamlib: read scores.tsv again after this write
  mkdir -p "$HARNESS_DIR/progress" 2>/dev/null
  printf '%s\t%s\t%s\t%s\n' "$(today)" "$1" "${2:--}" "$(printf '%s' "${3:-}" | tr '\n\r\t' '   ')" >> "$SCORES" 2>/dev/null || true
}

# Retired line format: - L0004 | retired date | reason | original date | scope | tag | text
retired_texts() {
  [ -f "$1" ] || return 0
  tr -d '\r' < "$1" | grep -E '^- [LG][0-9]+ \| ' \
    | awk '{ n = split($0, p, " [|] "); t = p[7]; for (i = 8; i <= n; i++) t = t " | " p[i]; print t }'
}
lesson_retired() { # <text> -> prints the retired line if the same text was retired
  local want; want="$(norm "$1")"
  [ -f "$RETIRED" ] || return 1
  tr -d '\r' < "$RETIRED" | grep -E '^- [LG][0-9]+ \| ' | while IFS= read -r line; do
    t="$(printf '%s\n' "$line" | awk '{ n = split($0, p, " [|] "); t = p[7]; for (i = 8; i <= n; i++) t = t " | " p[i]; print t }')"
    [ "$(norm "$t")" = "$want" ] && { printf '%s\n' "$line"; break; }
  done | grep . 
}
next_lesson_id() { # highest L number in lessons and retired, plus one
  local max
  max="$( { lesson_lines "$LESSONS"; [ -f "$RETIRED" ] && tr -d '\r' < "$RETIRED" | grep -E '^- L[0-9]+ \| '; } \
          | sed -E 's/^- L0*([0-9]+) .*$/\1/' | sort -n | tail -n 1)"
  printf 'L%04d' $(( ${max:-0} + 1 ))
}
lesson_due() { [ -f "$LESSON_DUE" ] && tr -d '\r' < "$LESSON_DUE" | head -n 1; }

# ---- 1.2.0: session heartbeat, loop limits, questions, dependencies, docs, catalog ----
ACTIVE="$HARNESS_DIR/progress/.active"             # epoch of the last harness action (not committed)
FSTART="$HARNESS_DIR/progress/.feature_start"      # "<id> <epoch>" written by feature.sh start
CATALOG="$HARNESS_DIR/memory/catalog.md"           # reusable requirements found in this project
GCATALOG="$HARNESS_DIR/memory/catalog-global.md"   # read-only copy of the main brain catalog
REQS="$HARNESS_DIR/docs/requirements.md"           # implemented requirements; done appends one line

epoch() { date +%s; }
# heartbeat — note that a session is working here. HX_NO_HEARTBEAT=1 turns it off (the installer).
heartbeat() {
  [ "${HX_NO_HEARTBEAT:-}" = "1" ] && return 0
  mkdir -p "$HARNESS_DIR/progress" 2>/dev/null
  epoch > "$ACTIVE" 2>/dev/null || true
}
# active_minutes — minutes since the last harness action, or nothing if none is recorded.
active_minutes() {
  local e; e="$(tr -dc '0-9' 2>/dev/null < "$ACTIVE")"
  [ -n "$e" ] && echo $(( ( $(epoch) - e ) / 60 ))
}

# json_str <text> — a JSON string literal.
json_str() {
  printf '"%s"' "$(printf '%s' "$1" | tr -d '\r' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/\t/\\t/g' | tr -d '\000-\010\013\014\016-\037' | awk 'NR > 1 { printf "\\n" } { printf "%s", $0 }')"
}
# feature_title_raw <line> — the title exactly as escaped in features.json (already valid JSON).
feature_title_raw() { printf '%s' "$1" | sed -E 's/^\{"id": "F[0-9]+", "status": "[a-z_]+", "title": "((\\.|[^"\\])*)".*$/\1/'; }

# Dependencies: an optional  , "after": ["F001", "F002"]  at the end of a feature line.
feature_after() { printf '%s' "$1" | sed -nE 's/.*, "after": \[([^]]*)\]\}$/\1/p' | tr -d '" ' | tr ',' ' '; }
deps_open() { # <line> -> ids it waits for that are not done
  local d s out=""
  for d in $(feature_after "$1"); do
    s="$(feature_state "$(feature_by_id "$d")")"
    [ "$s" = "done" ] || out="$out $d"
  done
  printf '%s' "${out# }"
}

# Questions to the user: progress/question_<id>.md exists while the feature waits on an answer.
question_file() { printf '%s/progress/question_%s.md' "$HARNESS_DIR" "$1"; }
question_open() { [ -f "$HARNESS_DIR/progress/question_$1.md" ]; }
question_text() { tr -d '\r' < "$(question_file "$1")" 2>/dev/null | sed -n 's/^Question: //p' | head -n 1; }
waiting_ids() { ls "$HARNESS_DIR"/progress/question_F*.md 2>/dev/null | sed -E 's|.*/question_(F[0-9]+)\.md$|\1|'; }

# next_ready — the first pending feature whose dependencies are done and that waits on no question.
next_ready() {
  local l id
  feature_lines | grep '"status": "pending"' | while IFS= read -r l; do
    id="$(feature_id "$l")"
    question_open "$id" && continue
    [ -z "$(deps_open "$l")" ] || continue
    printf '%s\n' "$l"; break
  done
}

# feature_hours <id> — hours since feature.sh start, if recorded.
feature_hours() {
  local fe; fe="$(start_epoch "$1")"
  [ -n "$fe" ] && echo $(( ( $(epoch) - fe ) / 3600 ))
}
over_budget() { # <id> -> prints hours when over FEATURE_BUDGET_HOURS
  local h; h="$(feature_hours "$1")"
  [ -n "$h" ] && [ "${FEATURE_BUDGET_HOURS:-0}" -gt 0 ] && [ "$h" -ge "$FEATURE_BUDGET_HOURS" ] && echo "$h"
}

# Attempts: failing test runs of a feature since its last start, from progress/scores.tsv.
attempts_since_start() {
  [ -f "$SCORES" ] || { echo 0; return; }
  tr -d '\r' < "$SCORES" | awk -F '\t' -v id="$1" '$3 == id { if ($2 == "start" || $2 == "resume") n = 0; else if ($2 == "attempt") n++ } END { print n + 0 }'
}
last_signatures() { # <id> -> failure signatures since start, oldest first
  [ -f "$SCORES" ] || return 0
  tr -d '\r' < "$SCORES" | awk -F '\t' -v id="$1" '$3 == id { if ($2 == "start" || $2 == "resume") s = ""; else if ($2 == "attempt") s = s substr($4, 5, index($4, " ") - 5) "\n" } END { printf "%s", s }'
}
# failure_signature — a checksum of the test output with digits removed (times, line numbers).
failure_signature() { tail -n 20 | tr -d '0-9\r' | tr -s ' ' | cksum | cut -d ' ' -f 1; }

# ---- requirement catalog (memory/catalog.md, memory/catalog-global.md) ----
# Line format: - C0001 | date | source | tag | text   (same shape as lessons)
catalog_lines() { [ -f "$1" ] && tr -d '\r' < "$1" | grep -E '^- [CR][0-9]+ \| ' || true; }

# Docs baseline: checksums of harness/docs/ when a feature starts, so "feature.sh docs" can prove
# a document changed without depending on git commits. "<cksum> <TAB> <path under docs/>".
DOCBASE="$HARNESS_DIR/progress/.docs_baseline"
docs_snapshot() {
  ( cd "$HARNESS_DIR/docs" 2>/dev/null && find . -type f -name '*.md' | sed 's|^\./||' | LC_ALL=C sort | while IFS= read -r f; do
      printf '%s\t%s\n' "$(tr -d '\r' < "$f" | cksum | cut -d ' ' -f 1)" "$f"
    done )
}

# ---- 1.2.2: upgrade notice ----
# upgrade_available -> the main harness's newer package version, or nothing.
upgrade_available() {
  local m v mine
  m="$(tr -d '\r\n' < "$HARNESS_DIR/.main" 2>/dev/null)"; [ -n "$m" ] || return 0
  v="$(tr -d '\r\n' < "$m/package/harness/VERSION" 2>/dev/null)"; [ -n "$v" ] || return 0
  mine="$(tr -d '\r\n' < "$HARNESS_DIR/VERSION" 2>/dev/null)"
  [ "$v" != "$mine" ] && [ "$(printf '%s\n%s\n' "$mine" "$v" | sort -V | tail -n 1)" = "$v" ] && echo "$v"
  return 0
}

# ---- 1.2.3: state lock and the roles gate ----
# state_lock — one writer at a time for the harness state (features.json, scores, lessons,
# catalog), so agents working at the same time cannot overwrite each other. The lock is a
# folder holding the owner's pid; a lock whose owner is gone is taken over. Released on exit.
LOCKDIR="$HARNESS_DIR/progress/.lock"
state_lock() {
  local waited=0 owner
  [ "$(cat "$LOCKDIR/pid" 2>/dev/null)" = "$$" ] && return 0   # this script holds it already
  mkdir -p "$HARNESS_DIR/progress" 2>/dev/null
  while ! mkdir "$LOCKDIR" 2>/dev/null; do
    owner="$(cat "$LOCKDIR/pid" 2>/dev/null)"
    if [ -n "$owner" ] && ! kill -0 "$owner" 2>/dev/null; then rm -rf "$LOCKDIR"; continue; fi
    if [ -z "$owner" ] && [ "$waited" -ge 5 ]; then rm -rf "$LOCKDIR"; continue; fi
    [ "$waited" -ge "${LOCK_WAIT:-60}" ] && { echo "harness: another agent is changing the harness state (pid ${owner:-?}) for over ${LOCK_WAIT:-60}s. Try again; if no agent is running, delete harness/progress/.lock" >&2; exit 1; }
    sleep 1; waited=$(( waited + 1 ))
  done
  echo "$$" > "$LOCKDIR/pid"
  trap 'rm -rf "$LOCKDIR"' EXIT
}

ROLES_CORE=" leader implementer reviewer arbiter scout documenter "
# added_roles -> the project's own roles (not leader, implementer, reviewer).
added_roles() {
  local f n
  for f in "$HARNESS_DIR"/roles/*.md; do
    [ -f "$f" ] || continue
    n="$(basename "$f" .md)"
    case "$n" in index|_template) continue;; esac
    case "$ROLES_CORE" in *" $n "*) continue;; esac
    echo "$n"
  done
}
# role_field <role> <key> -> a front matter value of harness/roles/<role>.md.
role_field() {
  tr -d '\r' < "$HARNESS_DIR/roles/$1.md" 2>/dev/null | awk -v k="$2" 'NR == 1 && $0 == "---" { f = 1; next } f && $0 == "---" { exit } f && index($0, k ":") == 1 { sub("^" k ":[ ]*", ""); print; exit }'
}
always_roles() { local r; for r in $(added_roles); do [ "$(role_field "$r" required)" = "always" ] && echo "$r"; done; return 0; }
role_report() { echo "$HARNESS_DIR/progress/$1_$2.md"; }
# report_verdict <file> -> PASS, FINDINGS, or nothing (the last "Verdict:" line decides).
report_verdict() {
  tr -d '\r' < "$1" 2>/dev/null | sed -nE 's/^[*_ ]*Verdict:[*_ ]*[[:space:]]*(PASS|FINDINGS).*/\1/p' | tail -n 1
}

# ---- 1.2.4: disputes between agents (the arbiter) ----
dispute_file() { echo "$HARNESS_DIR/progress/dispute_$1.md"; }
dispute_status() { tr -d '\r' 2>/dev/null < "$(dispute_file "$1")" | sed -n 's/^Status: //p' | tail -n 1; }
DISPUTE_KINDS="technical security data money compliance permissions business irreversible"
# model_ok <value> -> a model value Claude Code accepts in a sub-agent file.
model_ok() { case "$1" in sonnet|opus|haiku|fable|inherit|claude-*) return 0;; esac; return 1; }
effort_ok() { case "$1" in ""|low|medium|high|xhigh|max) return 0;; esac; return 1; }
# stub_model <role> / stub_effort <role> -> what its Claude Code sub-agent file should say.
# The arbiter's come from config.sh; the scout's and the documenter's from rung 1 of MODEL_LADDER.
stub_model() { case "$1" in arbiter) echo "${ARBITER_MODEL:-}";; scout|documenter) ladder_rung 1 | cut -d ' ' -f 1;; *) role_field "$1" model;; esac; }
stub_effort() { case "$1" in arbiter) arbiter_effort;; scout|documenter) ladder_rung 1 | cut -d ' ' -f 2;; *) role_field "$1" effort;; esac; }
# arbiter_effort — ARBITER_EFFORT, else high for opus ("" = the model's default).
arbiter_effort() { if [ -n "${ARBITER_EFFORT:-}" ]; then echo "$ARBITER_EFFORT"; elif [ "${ARBITER_MODEL:-}" = opus ]; then echo high; fi; }
# ---- 1.4.0: the model ladder (MODEL_LADDER: "model:effort" rungs, cheapest first) ----
ladder_size() { set -- $MODEL_LADDER; echo $#; }
# ladder_rung <n> -> "<model> <effort>" of rung n (below 1 = the first, past the top = the top).
ladder_rung() {
  local i=0 r last=""
  for r in $MODEL_LADDER; do i=$(( i + 1 )); last="$r"; [ "$i" -ge "${1:-1}" ] && break; done
  case "$last" in *:*) printf '%s %s\n' "${last%%:*}" "${last#*:}";; *) printf '%s \n' "$last";; esac
}
# Parking (1.4.0): progress/parked_<id> while a feature that has its own worktree is set aside.
parked_file() { echo "$HARNESS_DIR/progress/parked_$1"; }
is_parked() { [ -f "$HARNESS_DIR/progress/parked_$1" ]; }
# write_stub <role> -> (re)write .claude/agents/<role>.md from the role file. Generated: edit the role file.
write_stub() {
  local r="$1" d t m e
  d="$(role_field "$r" description)"; t="$(stub_tools "$r")"; m="$(stub_model "$r")"; e="$(stub_effort "$r")"
  mkdir -p "$PROJECT_DIR/.claude/agents"
  { printf -- '---\nname: %s\ndescription: %s\n' "$r" "$d"
    [ -n "$t" ] && printf "tools: %s\n" "$t"
    [ -n "$m" ] && printf 'model: %s\n' "$m"
    [ -n "$e" ] && printf 'effort: %s\n' "$e"
    printf -- '---\n\nRead and follow harness/roles/%s.md. Write your report where it says. Do not change\ncode, tests or documents unless that file allows it.\n\n<!-- Generated by harness/bin/role.sh subagent %s from harness/roles/%s.md and config.sh; edit those, then run it again. -->\n' "$r" "$r" "$r"
  } > "$PROJECT_DIR/.claude/agents/$r.md"
}
# set_dispute_status <id> <new status> (portable: no sed -i)
set_dispute_status() { local f; f="$(dispute_file "$1")"; sed "s/^Status: open\$/Status: $2/" "$f" > "$f.tmp" && mv "$f.tmp" "$f"; }
# stub_tools <role> -> the tools line its sub-agent gets ("" = all tools).
# Writes code: access: writes-code, or the implementer. Without an access line, keep what the stub has.
stub_tools() {
  local a s="$PROJECT_DIR/.claude/agents/$1.md"
  a="$(role_field "$1" access)"
  [ "$1" = "implementer" ] && a="writes-code"
  case "$a" in writes-code) echo ""; return;; writes-docs) echo "Read, Grep, Glob, Edit, Write, Bash"; return;; read-only) echo "Read, Grep, Glob, Bash"; return;; esac
  if [ -f "$s" ]; then tr -d '\r' < "$s" | sed -n 's/^tools: //p' | head -n 1; else echo "Read, Grep, Glob, Bash"; fi
}

# ---- 1.3.0: per-feature state, so several features can be in progress (PARALLEL > 1) ----
# progress/start_<id>: "<epoch> <checkpoint sha|none> <clean yes|no>". Older versions kept one
# feature in .feature_start, .docs_baseline and current.md: those are read as a fallback.
start_file()   { echo "$HARNESS_DIR/progress/start_$1"; }
docbase_file() { if [ -f "$HARNESS_DIR/progress/docbase_$1.tsv" ] || [ ! -f "$DOCBASE" ] || [ -f "$(start_file "$1")" ]; then echo "$HARNESS_DIR/progress/docbase_$1.tsv"; else echo "$DOCBASE"; fi; }
start_epoch() {
  local f fid fe; f="$(start_file "$1")"
  if [ -f "$f" ]; then tr -d '\r' < "$f" | cut -d ' ' -f 1; return; fi
  [ -f "$FSTART" ] || return 0; read -r fid fe < "$FSTART"; [ "$fid" = "$1" ] && echo "$fe"
}
checkpoint_of() {
  local f; f="$(start_file "$1")"
  if [ -f "$f" ]; then tr -d '\r' < "$f" | cut -d ' ' -f 2 | grep -v '^none$'; return; fi
  tr -d '\r' < "$CURRENT" 2>/dev/null | sed -nE 's/^Checkpoint: ([0-9a-f]+) .*$/\1/p' | head -n 1
}
checkpoint_clean() {
  local f; f="$(start_file "$1")"
  if [ -f "$f" ]; then tr -d '\r' < "$f" | cut -d ' ' -f 3; return; fi
  tr -d '\r' < "$CURRENT" 2>/dev/null | sed -nE 's/^Checkpoint: [0-9a-f]+ \(clean: (yes|no)\).*$/\1/p' | head -n 1
}
current_file() { if has_wt "$1" || [ -f "$HARNESS_DIR/progress/current_$1.md" ]; then echo "$HARNESS_DIR/progress/current_$1.md"; else echo "$CURRENT"; fi; }
in_progress_ids() { feature_lines | grep '"status": "in_progress"' | while IFS= read -r l; do printf '%s\n' "$(feature_id "$l")"; done; }
# Worktrees: <project>/.worktrees/<id> on branch harness/<id>; git-ignored through .git/info/exclude.
wt_dir()    { echo "$PROJECT_DIR/.worktrees/$1"; }
wt_branch() { echo "harness/$1"; }
has_wt()    { [ -e "$PROJECT_DIR/.worktrees/$1/.git" ]; }
feature_dir() { if has_wt "$1"; then wt_dir "$1"; else echo "$PROJECT_DIR"; fi; }
main_branch() { git -C "$PROJECT_DIR" symbolic-ref --short -q HEAD 2>/dev/null; }
# Paths a feature branch must not change: they are written only by the harness scripts in main.
STATE_PATHS="harness/features.json harness/progress harness/memory harness/docs/requirements.md"
state_pathspec() { for p in $STATE_PATHS; do printf ':(exclude)%s\n' "$p"; done; }
# git_dirty_outside_state — uncommitted changes other than the harness state files (parallel start).
git_dirty_outside_state() { git -C "$PROJECT_DIR" status --porcelain -- . $(state_pathspec) 2>/dev/null; }
# start_branch <id> — the branch the main folder was on when the feature started (parallel).
start_branch() { tr -d '\r' 2>/dev/null < "$(start_file "$1")" | cut -d ' ' -f 4; }
# commit_as_ok — COMMIT_AS is empty or "Name <email>".
commit_as_ok() { [ -z "$COMMIT_AS" ] || printf '%s' "$COMMIT_AS" | grep -Eq '^[^<>]*[^ <>][^<>]* <[^<> ]+>$'; }
# hx_git <args> — git for the harness's own commits: COMMIT_AS is the committer, the author stays the person.
hx_git() {
  if [ -n "$COMMIT_AS" ] && commit_as_ok; then
    local n="${COMMIT_AS% <*}" e="${COMMIT_AS##*<}"; e="${e%>}"
    GIT_COMMITTER_NAME="$n" GIT_COMMITTER_EMAIL="$e" git "$@"
  else git "$@"; fi
}
