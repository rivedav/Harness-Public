#!/usr/bin/env bash
# tests/team-mode.sh — fixture tests for the harness on throwaway git projects.
#   bash tests/team-mode.sh <scratch-folder> ["5 6"]   (optional: only these sections; 2 needs 1)
# Copies the main harness (bin/, package/) into <scratch-folder>/main with an empty brain, so the
# real brain, registry and projects are never touched (section 50 also copies the other core files). Exit 0 = every check passed.
# Several sections at once, each in its own scratch folder (helps where process starts are cheap;
# on a machine where they slow down system-wide, as measured on one Windows machine, it does not):
#   bash tests/run-sections.sh <scratch-folder> "4 10 24" [jobs]
# On Windows Git Bash, run the full suite in WSL and only the Windows-specific checks here:
#   bash tests/windows.sh <scratch-folder>   (one install; about 10 minutes on a slow machine)
set -u
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCR="${1:-}"; [ -n "$SCR" ] || { echo "usage: bash tests/team-mode.sh <scratch-folder>" >&2; exit 2; }
ONLY="${2:-}"
want() { local s; [ -z "$ONLY" ] && return 0; for s in "$@"; do case " $ONLY " in *" $s "*) return 0;; esac; done; return 1; }
FIX="$SRC/tests/fixtures"   # earlier harness versions, for the upgrade tests
rm -rf "$SCR"; mkdir -p "$SCR"; SCR="$(cd "$SCR" && pwd)"
export HX_NO_HEARTBEAT=1 GIT_AUTHOR_NAME="Fixture" GIT_AUTHOR_EMAIL="fixture@example.invalid" \
  GIT_COMMITTER_NAME="Fixture" GIT_COMMITTER_EMAIL="fixture@example.invalid"

PASS=0; FAIL=0; FAILED=""
pass() { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); FAILED="$FAILED
  - $1"; echo "FAIL: $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | tail -n 15 | sed 's/^/      /'; }
# ok "what" cmd ...   — the command must succeed;  no "what" cmd ... — it must fail
ok() { local d="$1"; shift; OUT="$("$@" 2>&1)"; RC=$?; if [ $RC -eq 0 ]; then pass; else fail "$d (exit $RC)" "$OUT"; fi; }
no() { local d="$1"; shift; OUT="$("$@" 2>&1)"; RC=$?; if [ $RC -ne 0 ]; then pass; else fail "$d (expected a refusal)" "$OUT"; fi; }
# has "what" "text"  — the last output contains text;  hasnt "what" "text"
has()   { case "$OUT" in *"$2"*) pass;; *) fail "$1: output lacks '$2'" "$OUT";; esac; }
hasnt() { case "$OUT" in *"$2"*) fail "$1: output has '$2'" "$OUT";; *) pass;; esac; }
eq() { [ "$2" = "$3" ] && pass || fail "$1: got '$2', expected '$3'"; }

# ---- a private copy of the main harness ----
M="$SCR/main"; mkdir -p "$M/brain"
cp -R "$SRC/bin" "$SRC/package" "$M/"
[ -f "$SRC/hm.cmd" ] && cp "$SRC/hm.cmd" "$M/"
printf '# Global lessons\n\n' > "$M/brain/lessons.md"

# mkproj <name> — a git project with one passing test, the harness installed and committed.
#   The test passes while fail.flag is absent; tests can create it to make the tests fail.
#   config.sh gets PARALLEL=1, TESTS_AT_ONCE=1, the strict review and documentation modes and the 1.8.0 rungs appended, the
#   starting point of most sections (32 to 35 turn the lean modes on, 36 to 38 the final check);
#   RAWCFG=1 keeps it as installed. More arguments go to install.sh (--profile NAME).
mkproj() {
  local p="$SCR/$1"; shift
  mkdir -p "$p/src" "$p/docs"
  printf 'one\n' > "$p/src/a.txt"; printf 'two\n' > "$p/src/b.txt"; printf 'three\n' > "$p/src/c.txt"
  printf '#!/usr/bin/env bash\n[ ! -f slow.flag ] || sleep 4\n[ ! -f fail.flag ] || { echo "a test fails:"; cat fail.flag; exit 1; }\necho ok\n' > "$p/test.sh"
  ( cd "$p" && git init -q -b main && git config core.autocrlf false && git add -A && git commit -q -m init ) || return 1
  bash "${MKM:-$M}/bin/install.sh" "$p" --test-cmd "bash test.sh" "$@" --yes >/dev/null 2>&1 || { echo "install failed in $p" >&2; return 1; }
  [ -n "${RAWCFG:-}" ] || printf '%s\n' PARALLEL=1 TESTS_AT_ONCE=1 'SECURITY_REVIEW_MODE="every_task"' 'REVIEW_GRANULARITY="per_task"' 'DOC_PASS_MODE="per_batch"' 'PRE_REVIEW="no"' 'START_RUNGS=""' LOW_STEPUP_AFTER=0 >> "$p/harness/config.sh"
  ( cd "$p" && git add -A && git commit -q -m "harness" ) || return 1
  echo "$p"
}
# cfg <project> 'LINE' ... — append settings to the project's config.sh (later lines win).
cfg() { local p="$1"; shift; printf '%s\n' "$@" >> "$p/harness/config.sh"; }
cfgc() { cfg "$@"; ( cd "$1" && git add harness/config.sh && git commit -q -m "config" ); }   # and commit it (PARALLEL start needs a clean tree)
F() { bash "$P/harness/bin/feature.sh" "$@"; }
B() { bash "$P/harness/bin/batch.sh" "$@"; }
# snap — a checksum of everything an install could change in project P.
snap() { ( cd "$P" && git status --porcelain && find harness .claude AGENTS.md CLAUDE.md -type f ! -name events.log ! -name .active 2>/dev/null | sort | while IFS= read -r f; do cksum "$f"; done ) | cksum; }

# ---- tests (each section starts from its own fixture) ----

if want 1 2; then
echo "== 1. PARALLEL=1: the 1.3.0 cycle is unchanged =="
P="$(mkproj solo)" || exit 1
ok "add" F add "First feature" "it works"
ok "start" F start F001
has "start prints the checkpoint" "Checkpoint"
ok "check passes" F check F001
no "done refused without review" F done F001 "summary"
ok "review approve" F review F001 APPROVE "tests pass"
no "done refused without docs record" F done F001 "summary"
ok "docs none" F docs F001 none "no document changes"
ok "roles none" F roles F001 none "no added roles"
ok "done" F done F001 "first feature finished"
has "done says Done" "Done F001"

fi
if want 1 2; then
echo "== 2. PARALLEL=1: questions and loop limits (1.3.0 behaviour) =="
ok "add F002" F add "Second feature"
ok "start F002" F start F002
ok "ask" F ask F002 "Which colour?"
no "check refused while waiting" F check F002
has "check names the wait" "waits on the user"
no "done refused while waiting" F done F002 "x"
ok "answer" F answer F002 "Blue"
ok "check after the answer" F check F002
echo same > "$P/fail.flag"
no "failure 1" F check F002
no "failure 2" F check F002
has "second same failure warns" "NO PROGRESS: same failure"
no "failure 3" F check F002
has "third same failure escalates" "now waits on the user"
eq "a question is open" "$(ls "$P/harness/progress/question_F002.md" 2>/dev/null | wc -l | tr -d ' ')" "1"
ok "answer resets attempts" F answer F002 "Try another way"
cfg "$P" 'MAX_ATTEMPTS=2'
echo alpha > "$P/fail.flag"; no "limit attempt 1" F check F002
echo beta > "$P/fail.flag";  no "limit attempt 2" F check F002
has "attempt limit escalates" "ATTEMPT LIMIT"
ok "answer" F answer F002 "Continue"
rm -f "$P/fail.flag"
ok "check green again" F check F002
ok "rollback in the main folder" F rollback F002 "abandon for the test"
has "rollback makes a lesson due" "lesson is now due"
no "start refused while a lesson is due" F start F002
ok "learn clears it" bash "$P/harness/bin/learn.sh" "fixture lesson: roll back cleanly"

fi
if want 3; then
echo "== 3. Team mode PARALLEL=3: a batch in worktrees, sync, done, rollback =="
P="$(mkproj par)" || exit 1
cfgc "$P" 'PARALLEL=3'
F add "Change a" >/dev/null; F add "Change b" >/dev/null; F add "Change c" >/dev/null; F add "Change d" >/dev/null
n=0; for x in a b c; do n=$((n + 1)); printf 'Risk: low\nTouches:\n- src/%s.txt\nQuestions: none\n' "$x" > "$P/harness/progress/scout_F00$n.md"; done
cp "$P/harness/progress/scout_F001.md" "$P/harness/progress/scout_F004.md"
B plan >/dev/null
sed -i 's/^(TODO: the leader writes.*$/Change the one file./' "$P/harness/progress/batch.md"
ok "check the batch of three" B check
ok "start F001" F start F001
ok "start F002" F start F002
ok "start F003" F start F003
no "a feature outside the batch is refused" F start F004
has "the refusal names the batch" "not in batch B001"
W1="$P/.worktrees/F001"; W2="$P/.worktrees/F002"
eq "F001 worktree exists" "$([ -e "$W1/.git" ] && echo yes)" "yes"
echo "one changed" > "$W1/src/a.txt"; echo "two changed" > "$W2/src/b.txt"
ok "check F001 in its worktree" F check F001
F review F001 APPROVE "ok" >/dev/null; F docs F001 none "no docs" >/dev/null; F roles F001 none "none" >/dev/null
ok "done F001 merges" F done F001 "a changed"
has "done F001 says merged" "Merged into main"
eq "main has F001's change" "$(cat "$P/src/a.txt")" "one changed"
F review F002 APPROVE "ok" >/dev/null; F docs F002 none "no docs" >/dev/null; F roles F002 none "none" >/dev/null
no "done F002 refused: main moved on" F done F002 "b changed"
has "refusal says sync" "sync F002"
ok "sync F002" F sync F002
ok "done F002 after sync" F done F002 "b changed"
eq "main has both changes" "$(cat "$P/src/a.txt") $(cat "$P/src/b.txt")" "one changed two changed"
echo "three changed" > "$P/.worktrees/F003/src/c.txt"
ok "rollback F003" F rollback F003 "abandon for the test"
has "work kept on a branch" "harness/rolled-back/F003-"
eq "main untouched by F003" "$(cat "$P/src/c.txt")" "three"
eq "F003 worktree removed" "$([ -e "$P/.worktrees/F003" ] && echo yes || echo no)" "no"

fi
if want 4; then
echo "== 4. Settings, the model ladder and test slots =="
P="$(mkproj slots)" || exit 1
L() { bash -c ". \"$P/harness/bin/lib.sh\"; $1"; }
ok "an old config.sh still loads" F list
eq "default ladder" "$(L 'echo $MODEL_LADDER')" "haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh"
eq "default team settings" "$(L 'echo $AGENTS_AT_ONCE $TESTS_AT_ONCE $TEST_WAIT $DECIDE "[$SHARED]" "[$HIGH_RISK]" "$DOC_PATHS"')" "12 1 1800 user [] [] *.md docs/"
eq "rung 0 is the first" "$(L 'ladder_rung 0')" "haiku medium"
eq "rung 3" "$(L 'ladder_rung 3')" "sonnet high"
eq "past the top is the top" "$(L 'ladder_rung 9')" "opus xhigh"
eq "ladder size" "$(L 'ladder_size')" "5"
eq "a rung without effort" "$(L 'MODEL_LADDER="sonnet opus:max"; ladder_rung 1 | sed "s/ $/[none]/"; ladder_rung 2')" "sonnet[none]
opus max"
eq "scout and documenter stubs follow the ladder" "$(L 'echo $(stub_model scout) $(stub_effort scout) $(stub_model documenter) $(stub_effort documenter)')" "haiku medium haiku medium"
eq "docs-only tools" "$(L 'role_field() { echo writes-docs; }; stub_tools documenter')" "Read, Grep, Glob, Edit, Write, Bash"
eq "core roles" "$(L 'echo "$ROLES_CORE"')" " leader implementer reviewer arbiter scout documenter "
eq "the lock is re-entrant" "$(L 'state_lock; state_lock; echo again')" "again"
eq "parked file helpers" "$(L 'is_parked F009 && echo yes || echo no; basename "$(parked_file F009)"')" "no
parked_F009"
cfgc "$P" 'PARALLEL=2' 'TESTS_AT_ONCE=1'
SLOT="$P/harness/progress/.testslot.1"
export GO4="$SCR/go4"; rm -f "$GO4"   # the first run keeps its slot until this file exists, however slow the machine
( L 'TEST_COMMAND="i=0; while [ ! -f \"\$GO4\" ] && [ \$i -lt 3000 ]; do sleep 0.2; i=\$((i + 1)); done"; run_tests' >/dev/null 2>&1 ) & bg=$!
i=0; while [ ! -f "$SLOT/pid" ] && [ $i -lt 600 ]; do sleep 0.2; i=$((i + 1)); done
OUT="$(HX_SLOT_WAIT=0 L 'run_tests' 2>&1)"; RC=$?
eq "no free slot: exit 75" "$RC" "75"
has "no free slot: says so" "no free test slot"
touch "$GO4"; wait $bg
eq "the slot is released after the run" "$([ -d "$SLOT" ] && echo held || echo free)" "free"
mkdir -p "$SLOT"; echo 999999 > "$SLOT/pid"
ok "a dead owner's slot is taken over" L 'HX_SLOT_WAIT=3 run_tests'
F add "Guarded" >/dev/null; F start F001 >/dev/null 2>&1
echo red > "$P/fail.flag"
sleep 3600 >/dev/null 2>&1 & holder=$!   # holds the slot until the kill below, however slow the run
mkdir -p "$SLOT"; echo "$holder" > "$SLOT/pid"
OUT="$(echo '{"session_id": "s1"}' | bash "$P/harness/hooks/stop_until_green.sh" 2>&1)"; RC=$?
kill "$holder" 2>/dev/null; wait "$holder" 2>/dev/null; rm -rf "$SLOT"
eq "the stop hook does not wait for a busy slot" "$RC" "0"
rm -f "$P/fail.flag"

fi
if want 5; then
echo "== 5. teamlib: paths, reports, plan, risk, rungs =="
P="$(mkproj units)" || exit 1
T() { bash -c ". \"$P/harness/bin/lib.sh\"; . \"$P/harness/bin/teamlib.sh\"; $1"; }
yn() { T "$1 && echo yes || echo no"; }
eq "a folder covers a file in it" "$(yn 'covers src/ src/a.txt')" "yes"
eq "a file covers only itself" "$(yn 'covers src/a.txt src/ab.txt')" "no"
eq "a pattern covers across folders" "$(yn "covers 'apps/*.ts' apps/x/y.ts")" "yes"
eq "a pattern does not cover other names" "$(yn "covers 'apps/*.ts' apps/x/y.json")" "no"
eq "a folder overlaps a path inside it" "$(yn 'overlaps src/ src/a/b')" "yes"
eq "a path inside overlaps its folder" "$(yn 'overlaps src/a/x.ts src/a/')" "yes"
eq "two files do not overlap" "$(yn 'overlaps src/a src/b')" "no"
eq "sibling folders do not overlap" "$(yn 'overlaps src/a/ src/b/')" "no"
eq "a pattern without a folder overlaps everything" "$(yn "overlaps '*.md' x/y")" "yes"
eq "a pattern overlaps by its folder" "$(yn "overlaps 'apps/*.ts' apps/x.json")" "yes"
eq "paths are normalised" "$(T 'norm_path "  \`./src\\c.txt\`  "')" "src/c.txt"
mkdir -p "$P/harness/progress"
printf '# Scout: F001 \342\200\224 x\r\n**Risk:** high \342\200\224 changes the login check\r\nSize: small\r\n**Touches:**\r\n- `src/a.txt`\r\n- ./src/b/\r\nDocs:\r\n- harness/docs/architecture.md\r\nShared: e2e-lane pnpm-lock.yaml\r\nQuestions: none\r\n' > "$P/harness/progress/scout_F001.md"
eq "scout risk (CRLF, bold)" "$(T 'first_word_lc "$(scout_field F001 Risk)"')" "high"
eq "scout touches" "$(T 'scout_list F001 Touches | tr "\n" " "')" "src/a.txt src/b/ "
eq "scout docs" "$(T 'scout_list F001 Docs')" "harness/docs/architecture.md"
eq "scout shared" "$(T 'scout_field F001 Shared')" "e2e-lane pnpm-lock.yaml"
eq "scout questions" "$(T 'scout_field F001 Questions')" "none"
eq "inline list and none" "$(printf 'Touches: none\n' > "$P/harness/progress/scout_F008.md"; T 'scout_list F008 Touches | wc -l | tr -d " "')" "0"
cat > "$P/harness/progress/batch.md" <<'EOP'
# Batch B007
Created: 2026-12-14

## F001 — first
Risk: low
Fence:
- `./src\c.txt`
- src/d/
Shared: e2e-lane
Brief:
Build it.
- not a fence line

## F002 — second
**Risk:** medium
**Fence:**
* src/e.txt
Shared:
Brief:
Other.

## Later
- F003 — overlaps F001
EOP
eq "plan id" "$(T 'batch_plan_id')" "B007"
eq "plan tasks" "$(T 'batch_tasks | tr "\n" " "')" "F001 F002 "
eq "plan fence, normalised" "$(T 'plan_list F001 Fence | tr "\n" " "')" "src/c.txt src/d/ "
eq "plan fence, bold key and star items" "$(T 'plan_list F002 Fence')" "src/e.txt"
eq "plan risk, bold key" "$(T 'plan_field F002 Risk')" "medium"
eq "plan shared" "$(T 'plan_field F001 Shared')" "e2e-lane"
eq "no open batch before check" "$(yn 'batch_lists F001')" "no"
eq "claims: fence, both Shared lines and the SHARED folders they reach" "$(T 'SHARED="src/ e2e-lane"; classify_shared; task_claims F001 plan | tr "\n" " "')" "p:pnpm-lock.yaml p:src/ p:src/c.txt p:src/d/ t:e2e-lane "
eq "claims from the scout: Touches and Shared" "$(T 'task_claims F001 scout | tr "\n" " "')" "p:pnpm-lock.yaml p:src/a.txt p:src/b/ t:e2e-lane "
eq "disjoint fences do not clash" "$(yn 'claims_clash F001 F002 plan >/dev/null')" "no"
eq "a SHARED_FILES folder makes them clash" "$(yn 'SHARED_FILES="src/"; claims_clash F001 F002 plan >/dev/null')" "yes"
printf 'Risk: low\nTouches:\n- src/z.txt\nShared: e2e-lane\nQuestions: none\n' > "$P/harness/progress/scout_F005.md"
eq "the same resource clashes" "$(T 'claims_clash F001 F005 scout')" "e2e-lane"
eq "risk: the highest of scout and plan" "$(T 'effective_risk F001')" "high"
printf 'Risk: low\nTouches:\n- src/auth/x.ts\nQuestions: none\n' > "$P/harness/progress/scout_F004.md"
eq "risk: a low scout" "$(T 'effective_risk F004')" "low"
eq "risk: a HIGH_RISK path" "$(T 'HIGH_RISK="src/auth/"; effective_risk F004')" "high"
eq "risk: nothing recorded" "$(T 'effective_risk F009')" "medium"
printf '2026-12-14\trisk\tF004\thigh found a token check\n' >> "$P/harness/progress/scores.tsv"
eq "risk: a record raises it" "$(T 'effective_risk F004')" "high"
printf '2026-12-14\trisk\tF001\tlow trust me\n' >> "$P/harness/progress/scores.tsv"
eq "risk: a lower record does not lower the scout's" "$(T 'effective_risk F001')" "high"
eq "rung: medium implementer" "$(T 'rung_for F009 implementer')" "2"
eq "rung: high implementer" "$(T 'rung_for F004 implementer')" "4"
printf 'Risk: low\nTouches:\n- src/y.txt\nQuestions: none\n' > "$P/harness/progress/scout_F006.md"
eq "rung: low implementer" "$(T 'rung_for F006 implementer')" "2"
eq "rung: the reviewer is never below 3" "$(T 'rung_for F006 reviewer')" "3"
printf '2026-12-14\tstart\tF006\t\n2026-12-14\tstepup\tF006\tleader\n2026-12-14\treject\tF006\tbad\n2026-12-14\tresume\tF006\t\n' >> "$P/harness/progress/scores.tsv"
eq "rung: each step-up and REJECT adds one; resume keeps them" "$(T 'rung_for F006 implementer')" "4"
printf '2026-12-14\tstepup\tF006\tx\n2026-12-14\tstepup\tF006\ty\n' >> "$P/harness/progress/scores.tsv"
eq "rung: capped at the top" "$(T 'rung_for F006 implementer')" "5"
printf '2026-12-14\tstart\tF006\t\n' >> "$P/harness/progress/scores.tsv"
eq "rung: a new start drops the step-ups" "$(T 'rung_for F006 implementer')" "2"
eq "rung: first scout" "$(T 'rung_for F007 scout')" "1"
eq "rung: a second scout run" "$(T 'rung_for F001 scout')" "2"
eq "rung: documenter" "$(T 'rung_for F001 documenter')" "1"
printf -- '---\nname: security-reviewer\ndescription: x\nmodel: opus\n---\n' > "$P/harness/roles/security-reviewer.md"
eq "rung: an added role keeps its own model as a floor" "$(T 'rung_for F009 security-reviewer')" "4"
OUT="$(T 'model_line F009 implementer')"; has "model line" "model=sonnet effort=medium rung=2/5"
OUT="$(T 'model_line F009 arbiter')"; has "arbiter model line" "model=opus"
( cd "$P" && git switch -q -c harness/F008 && echo new > src/new.txt && git add src/new.txt && git commit -q -m new && git switch -q main )
eq "branch files" "$(T 'branch_files F008')" "src/new.txt"
eq "no branch, no files" "$(T 'branch_files F099 | wc -l | tr -d " "')" "0"
rm -f "$P/harness/progress/batch.md"

fi
if want 6; then
echo "== 6. Models, step-ups and questions under DECIDE=advisor =="
P="$(mkproj models)" || exit 1
F add "Low task" >/dev/null; F add "Medium task" >/dev/null
printf 'Risk: low\nTouches:\n- src/a.txt\nQuestions: none\n' > "$P/harness/progress/scout_F001.md"
ok "model for a low implementer" F model F001 implementer
has "low: rung 2" "model=sonnet effort=medium rung=2/5"
ok "model for a medium implementer" F model F002 implementer
has "medium: rung 2" "model=sonnet effort=medium rung=2/5"
ok "model for the scout of a scouted task" F model F001 scout
has "re-scout: rung 2" "rung=2/5"
no "model needs a known role" F model F001 juggler
ok "risk raised" F risk F002 high "it changes the token check"
OUT="$(F model F002 implementer)"; has "high: rung 4" "model=opus effort=high rung=4/5"
no "risk takes low, medium or high" F risk F002 extreme "x"
ok "start F001" F start F001
ok "stepup" F stepup F001 "the builder handed back without a pass"
OUT="$(F model F001 implementer)"; has "a step-up adds a rung" "rung=3/5"
OUT="$(F model F001 reviewer)"; has "the reviewer follows" "rung=3/5"
ok "test runs the tests" F test F001
has "test says PASS" "PASS"
echo red > "$P/fail.flag"
no "test can be red" F test F001
eq "a red test is not an attempt" "$(bash -c ". '$P/harness/bin/lib.sh'; attempts_since_start F001")" "0"
rm -f "$P/fail.flag"
ok "ask with a kind" F ask F001 business "Which rate applies?"
eq "the kind is recorded" "$(grep -c '^Kind: business' "$P/harness/progress/question_F001.md")" "1"
eq "the question is the text" "$(grep -c '^Question: Which rate applies?' "$P/harness/progress/question_F001.md")" "1"
F answer F001 "the standard one" >/dev/null
cfg "$P" 'DECIDE="advisor"'
no "advisor: no kind is refused" F ask F001 "Which library?"
has "the refusal names the arbiter" "arbitrate F001 technical"
no "advisor: technical is not a user kind" F ask F001 technical "Which library?"
ok "advisor: a reserved kind goes to the user" F ask F001 money "Charge tax on deposits?"
F answer F001 "yes" >/dev/null
echo same > "$P/fail.flag"
no "fail 1" F check F001; no "fail 2" F check F001; no "fail 3" F check F001
has "advisor: no progress steps up" "STEP UP"
eq "no question after a step-up" "$([ -f "$P/harness/progress/question_F001.md" ] && echo open || echo none)" "none"
eq "attempts start again" "$(bash -c ". '$P/harness/bin/lib.sh'; attempts_since_start F001")" "0"
OUT="$(F model F001 implementer)"; has "the step-up raised the rung" "rung=4/5"
no "fail 4" F check F001; no "fail 5" F check F001; no "fail 6" F check F001
has "second step-up" "STEP UP"
OUT="$(F model F001 implementer)"; has "now at the top" "rung=5/5"
no "fail 7" F check F001; no "fail 8" F check F001; no "fail 9" F check F001
has "at the top it goes to the user" "now waits on the user"
eq "the question is open" "$([ -f "$P/harness/progress/question_F001.md" ] && echo open || echo none)" "open"
F answer F001 "try again" >/dev/null; rm -f "$P/fail.flag"
cfg "$P" 'DECIDE="advisor"' 'MAX_ATTEMPTS=2'
F rollback F001 "reset for the next check" >/dev/null; bash "$P/harness/bin/learn.sh" "fixture: reset" >/dev/null
F start F001 >/dev/null
echo alpha > "$P/fail.flag"; no "limit 1" F check F001
echo beta > "$P/fail.flag"; no "limit 2" F check F001
has "advisor: the attempt limit steps up too" "STEP UP (attempt limit)"
rm -f "$P/fail.flag"
fi
if want 7; then
echo "== 7. Parking: a task that waits on the user holds no seat =="
P="$(mkproj "park app")" || exit 1
cfgc "$P" 'PARALLEL=2'
for t in "Park a" "Park b" "Park c"; do F add "$t" >/dev/null; done
n=0; for x in a b c; do n=$((n + 1)); printf 'Risk: low\nTouches:\n- src/%s.txt\nQuestions: none\n' "$x" > "$P/harness/progress/scout_F00$n.md"; done
B plan >/dev/null
sed -i 's/^(TODO: the leader writes.*$/Change the one file./' "$P/harness/progress/batch.md"
B check >/dev/null; F start F001 >/dev/null; F start F002 >/dev/null
W1="$P/.worktrees/F001"; W2="$P/.worktrees/F002"
echo "a2" > "$W1/src/a.txt"
F review F001 APPROVE "ok before the park" >/dev/null
ok "ask parks a worktree feature" F ask F001 "Which colour?"
has "says parked" "parked"
eq "a parked feature is pending" "$(F list | grep '^F001' | awk '{print $2}')" "pending"
OUT="$(F list)"; has "list marks it" "[PARKED]"
eq "the worktree stays" "$([ -e "$W1/.git" ] && echo yes || echo no)" "yes"
no "check refuses a parked feature" F check F001
has "with the resume hint" "feature.sh start F001"
OUT="$(B)"; has "batch status shows it" "Parked: F001"
awk '/^## Later/ { print "## F003 — Park c\nRisk: low\nFence:\n- src/c.txt\nShared:\nBrief:\nChange the one file.\n" } { print }' "$P/harness/progress/batch.md" > "$SCR/b7.md" && cp "$SCR/b7.md" "$P/harness/progress/batch.md"
ok "the freed seat takes another task (check again)" B check
ok "start F003 in the parked task's seat" F start F003
F answer F001 "blue" >/dev/null
no "resume refused while both seats are taken" F start F001
has "names the seats" "PARALLEL=2"
echo "c2" > "$P/.worktrees/F003/src/c.txt"
F review F003 APPROVE "ok" >/dev/null; F docs F003 none "none" >/dev/null; F roles F003 none "none" >/dev/null
ok "done F003" F done F003 "c"
ok "start resumes the answered task" F start F001
has "says resumed" "Resumed F001"
has "says sync" "sync F001"
eq "resume keeps the original start" "$(grep -c "	start	F001" "$P/harness/progress/scores.tsv")" "1"
eq "attempts start again" "$(bash -c ". '$P/harness/bin/lib.sh'; attempts_since_start F001")" "0"
ok "park by hand" F park F001 "waiting for the design"
OUT="$(F list)"; has "parked by hand" "[PARKED]"
ok "start resumes it again" F start F001
F sync F001 >/dev/null; F docs F001 none "none" >/dev/null; F roles F001 none "none" >/dev/null
ok "done after resume: the review before the park still counts" F done F001 "a"
echo same > "$W2/fail.flag"
F check F002 >/dev/null 2>&1; F check F002 >/dev/null 2>&1
no "third same failure" F check F002
has "the escalation parks it" "parked"
eq "no lock left behind" "$([ -d "$P/harness/progress/.lock" ] && echo yes || echo no)" "no"
eq "escalated task is pending" "$(F list | grep '^F002' | awk '{print $2}')" "pending"
ok "rollback accepts a parked task" F rollback F002 "fixture: abandon"
has "keeps the work on a branch" "harness/rolled-back/F002-"
eq "no parked file after rollback" "$([ -f "$P/harness/progress/parked_F002" ] && echo yes || echo no)" "no"
bash "$P/harness/bin/learn.sh" "fixture: parked rollback" >/dev/null
P="$(mkproj park-one)" || exit 1
F add "One" >/dev/null; F start F001 >/dev/null
ok "PARALLEL=1: ask" F ask F001 "Which?"
eq "PARALLEL=1: ask does not park" "$(F list | grep '^F001' | awk '{print $2}')" "in_progress"
F answer F001 "x" >/dev/null
no "PARALLEL=1: park is refused" F park F001 "x"
fi
if want 8; then
echo "== 8. batch.sh: status, scouts, plan, check =="
P="$(mkproj "team app")" || exit 1
cfgc "$P" 'PARALLEL=3'
# scout <id> <risk> "<touches>" [shared] [questions]
scout() { { printf '# Scout: %s\nRisk: %s — fixture\nSize: small\nTouches:\n' "$1" "$2"; for t in $3; do printf -- '- %s\n' "$t"; done
  printf 'Docs:\n- harness/docs/architecture.md\nShared: %s\nQuestions: %s\n' "${4:-none}" "${5:-none}"; } > "$P/harness/progress/scout_$1.md"; }
brief() { awk '/^\(TODO: the leader writes/ { print "Build it; share nothing; touch only the fence."; next } { print }' "$P/harness/progress/batch.md" > "$SCR/b8.tmp" && mv "$SCR/b8.tmp" "$P/harness/progress/batch.md"; }
for t in "Change a" "Change b" "Overlap a" "Risky" "Unscouted" "Unclear"; do F add "$t" >/dev/null; done
F add "After b" --after F002 >/dev/null; F add "Change c" >/dev/null
scout F001 low "src/a.txt"; scout F002 medium "src/b.txt"; scout F003 low "src/"; scout F004 high "src/auth/x.txt"
scout F006 low "src/u.txt" none "Which tax rate applies?"; scout F007 low "src/after.txt"; scout F008 low "src/c.txt"
ok "status" B
has "status shows team mode" "Team mode: up to 3"
ok "scouts" B scouts
has "scouts lists the unscouted feature" "F005"
hasnt "scouts skips scouted features" "F001  "
has "scouts names the scout's model" "model=haiku effort=medium"
ok "plan" B plan
has "plan takes F001" "F001"
eq "the plan has the first three disjoint tasks" "$(bash -c ". '$P/harness/bin/lib.sh'; . '$P/harness/bin/teamlib.sh'; batch_tasks | tr '\n' ' '")" "F001 F002 F008 "
LATER="$(sed -n '/^## Later/,$p' "$P/harness/progress/batch.md")"
case "$LATER" in *"F003"*"overlaps F001"*) pass;; *) fail "F003 is later: overlaps F001" "$LATER";; esac
case "$LATER" in *"F004"*"high risk"*) pass;; *) fail "F004 is later: high risk" "$LATER";; esac
case "$LATER" in *"F005"*"no scout report"*) pass;; *) fail "F005 is later: no scout report" "$LATER";; esac
case "$LATER" in *"F006"*"questions"*) pass;; *) fail "F006 is later: questions" "$LATER";; esac
case "$LATER" in *"F007"*"after F002"*) pass;; *) fail "F007 is later: after F002" "$LATER";; esac
no "check refuses a brief left as TODO" B check
has "the refusal names the brief" "brief"
brief
cp "$P/harness/progress/batch.md" "$SCR/good8.md"
sed -i 's|^- src/a.txt$|- src/z.txt|' "$P/harness/progress/batch.md"
no "check refuses a fence that misses the scout's Touches" B check
has "names the missing path" "src/a.txt"
cp "$SCR/good8.md" "$P/harness/progress/batch.md"; sed -i 's|^- src/a.txt$|- src/a.txt\n- harness/docs/|' "$P/harness/progress/batch.md"
no "check refuses a fence on harness state" B check
has "names harness state" "harness state"
cp "$SCR/good8.md" "$P/harness/progress/batch.md"; sed -i 's|^- src/b.txt$|- src/b.txt\n- src/|' "$P/harness/progress/batch.md"
no "check refuses overlapping fences" B check
has "names the overlap" "overlap"
cp "$SCR/good8.md" "$P/harness/progress/batch.md"
cfgc "$P" 'SHARED="src/"'
no "check refuses files inside one SHARED folder" B check
cfgc "$P" 'SHARED=""'
scout F001 low "src/a.txt" e2e-lane; scout F002 medium "src/b.txt" e2e-lane
no "check refuses two tasks on one resource" B check
has "names the resource" "e2e-lane"
scout F001 low "src/a.txt"; scout F002 medium "src/b.txt"
printf '\n## F004 — Risky\nRisk: high\nFence:\n- src/auth/x.txt\nShared:\nBrief:\nCareful.\n' > "$SCR/extra8.md"
awk -v x="$SCR/extra8.md" '/^## Later/ { while ((getline l < x) > 0) print l; print "" } { print }' "$SCR/good8.md" > "$P/harness/progress/batch.md"
no "check refuses a high-risk task beside others" B check
has "names the alone rule" "alone"
cfgc "$P" 'PARALLEL=2'
cp "$SCR/good8.md" "$P/harness/progress/batch.md"
no "check refuses more tasks than PARALLEL" B check
has "names PARALLEL" "PARALLEL=2"
cfgc "$P" 'PARALLEL=3'
F add "Solo" >/dev/null; F start F009 >/dev/null 2>&1
no "check refuses while a feature runs outside the batch" B check
has "names the outside feature" "F009"
F rollback F009 "fixture" >/dev/null 2>&1; bash "$P/harness/bin/learn.sh" "fixture: outside feature" >/dev/null
ok "check passes" B check
has "check says checked" "checked"
eq "the batch is open" "$(bash -c ". '$P/harness/bin/lib.sh'; . '$P/harness/bin/teamlib.sh'; batch_open_id")" "B001"
no "plan refuses while a batch is open" B plan
P2="$P"
P="$(mkproj solo-plan)" || exit 1
cfgc "$P" 'PARALLEL=3'
F add "Risky one" >/dev/null; F add "Risky two" >/dev/null
scout F001 high "src/a.txt"; scout F002 high "src/b.txt"
ok "plan with only high-risk tasks" B plan
has "one goes alone, solo" "start it solo"
has "names F001" "F001"
eq "no plan file for one task" "$([ -f "$P/harness/progress/batch.md" ] && echo yes || echo no)" "no"
P="$P2"
fi
if want 9; then
echo "== 9. Batch gates: solo start, docs batch, fence, high risk =="
P="$(mkproj "gates app")" || exit 1
cfgc "$P" 'PARALLEL=2'
for t in "Fence a" "Fence b" "Solo c"; do F add "$t" >/dev/null; done
printf 'Risk: low\nTouches:\n- src/a.txt\nQuestions: none\n' > "$P/harness/progress/scout_F001.md"
printf 'Risk: medium\nTouches:\n- src/b.txt\nQuestions: none\n' > "$P/harness/progress/scout_F002.md"   # only a low task may run beside a high one
ok "solo start with no batch open" F start F003
has "it runs alone in the main folder" "main folder"
eq "no worktree for a solo start" "$([ -e "$P/.worktrees/F003" ] && echo yes || echo no)" "no"
no "docs batch refused outside a batch" F docs F003 batch "architecture"
has "names the open batch rule" "open batch"
no "a second start beside a solo feature" F start F001
has "names the running feature" "F003"
no "no plan while a solo feature runs" B plan
F rollback F003 "fixture" >/dev/null; bash "$P/harness/bin/learn.sh" "fixture: solo start" >/dev/null
ok "solo start with --worktree" F start F003 --worktree
eq "it has a worktree" "$([ -e "$P/.worktrees/F003/.git" ] && echo yes || echo no)" "yes"
F rollback F003 "fixture" >/dev/null; bash "$P/harness/bin/learn.sh" "fixture: solo worktree" >/dev/null
B plan >/dev/null
sed -i 's/^(TODO: the leader writes.*$/Change the one file./' "$P/harness/progress/batch.md"
ok "check the batch" B check
cp "$P/harness/progress/batch.md" "$SCR/b9.md"
printf '\nA note added after the check.\n' >> "$P/harness/progress/batch.md"
no "start refused after the plan changed" F start F001
has "says check again" "batch.sh check"
cp "$SCR/b9.md" "$P/harness/progress/batch.md"
ok "start F001" F start F001
ok "start F002" F start F002
W1="$P/.worktrees/F001"; W2="$P/.worktrees/F002"
echo "a2" > "$W1/src/a.txt"; echo "c2" > "$W1/src/c.txt"
echo "b2" > "$W2/src/b.txt"; echo "new" > "$W2/src/new.txt"
for i in F001 F002; do F review $i APPROVE "ok" >/dev/null; F roles $i none "none" >/dev/null; done
ok "docs batch for a batch task" F docs F001 batch "architecture"
has "the name becomes a harness doc path" "harness/docs/architecture.md"
F docs F002 none "no docs" >/dev/null
F risk F001 high "fixture: found a token check" >/dev/null
no "a high-risk task is not done while another runs" F done F001 "a"
has "names the alone rule" "finished alone"
F risk F001 low "fixture: the scout was right" >/dev/null
no "done refused: a changed file outside the fence" F done F001 "a"
has "names the file" "src/c.txt"
has "names the fix" "batch.sh check"
no "done refused: a new untracked file outside the fence" F done F002 "b"
has "names the untracked file" "src/new.txt"
echo three > "$W1/src/c.txt"
ok "done F001 once the stray change is undone" F done F001 "a"
eq "done touched .batch_done" "$([ -f "$P/harness/progress/.batch_done" ] && echo yes || echo no)" "yes"
no "close refused while a task of the batch runs" B close
has "names the running task" "F002"
awk '{ print } /^- src\/b.txt$/ { print "- src/new.txt" }' "$P/harness/progress/batch.md" > "$SCR/b9b.md" && cp "$SCR/b9b.md" "$P/harness/progress/batch.md"
no "done refused while the amended plan is unchecked" F done F002 "b"
ok "check again after amending the fence" B check
F sync F002 >/dev/null
ok "done F002 with the amended fence" F done F002 "b"
eq "main has both tasks" "$(cat "$P/src/a.txt") $(cat "$P/src/b.txt") $(cat "$P/src/new.txt") $(cat "$P/src/c.txt")" "a2 b2 new three"
no "F003 waits for the next batch" F start F003
ok "status once the batch's tasks are done" B
has "points to the documentation pass" "documentation pass"
has "names the documenter's report" "documenter_B001.md"
has "gives the documenter's model" "model=haiku"
has "lists what was left to the pass" "F001: harness/docs/architecture.md"
no "close refused without the documenter's report" B close
has "names the report" "documenter_B001.md"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"; touch -t 200101010000 "$P/harness/progress/documenter_B001.md"
no "close refused: the report is older than the last done" B close
has "says older" "older"
printf 'Verdict: FINDINGS (1)\n' > "$P/harness/progress/documenter_B001.md"
no "close refused: the report is not a PASS" B close
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
no "close refused: a deferred document is unchanged" B close
has "names the document" "harness/docs/architecture.md"
printf 'Verdict: PASS\nUnchanged: architecture.md — the change adds no component\n' > "$P/harness/progress/documenter_B001.md"
echo "x" >> "$P/src/a.txt"
no "close refused: a changed file that is not documentation" B close
has "lists it" "src/a.txt"
hasnt "a bare document name means the one in harness/docs/" "has not changed since the batch was checked"
printf '**Verdict:** PASS\r\n- **Unchanged:** `architecture` — the change adds no component\r\n' > "$P/harness/progress/documenter_B001.md"
no "close still refused for the file that is not documentation" B close
hasnt "a decorated Unchanged line counts too" "has not changed since the batch was checked"
( cd "$P" && git checkout -q -- src/a.txt )
printf 'Batch B001 notes.\n' > "$P/docs/notes.md"
printf '\nThe batch B001 change.\n' >> "$P/harness/docs/architecture.md"
ok "close, run from the project folder" bash -c "cd '$P' && bash harness/bin/batch.sh close"
has "says committed" "documentation pass"
has "lists the committed file" "docs/notes.md"
eq "close committed only the docs" "$(cd "$P" && git show --name-only --format= HEAD | tr '\n' ' ')" "docs/notes.md harness/docs/architecture.md "
eq "the plan is archived" "$([ -f "$P/harness/progress/archive/batch_B001.md" ] && echo yes || echo no)" "yes"
eq "no open batch after close" "$(bash -c ". '$P/harness/bin/lib.sh'; . '$P/harness/bin/teamlib.sh'; batch_open_id")" ""
ok "a start is allowed after close" F start F003
fi
if want 10; then
echo "== 10. Roles, settings, briefing, status, doctor, score =="
P="$(mkproj "roles app")" || exit 1
eq "the scout role is installed" "$([ -f "$P/harness/roles/scout.md" ] && echo yes || echo no)" "yes"
eq "the documenter role is installed" "$([ -f "$P/harness/roles/documenter.md" ] && echo yes || echo no)" "yes"
eq "both have index rows" "$(grep -c '`scout.md`\|`documenter.md`' "$P/harness/roles/index.md")" "2"
ok "doctor passes on a fresh install" bash "$P/harness/bin/doctor.sh"
hasnt "no warning about the scout role" "roles/scout.md"
hasnt "no warning about the documenter role" "roles/documenter.md"
hasnt "no shipped role file looks unfilled" "still has template text"
ok "register the sub-agents" bash "$P/harness/bin/role.sh" subagent --all
A="$P/.claude/agents"
eq "scout model" "$(tr -d '\r' < "$A/scout.md" | sed -n 's/^model: //p')" "haiku"
eq "scout effort" "$(tr -d '\r' < "$A/scout.md" | sed -n 's/^effort: //p')" "medium"
eq "scout only reads" "$(tr -d '\r' < "$A/scout.md" | sed -n 's/^tools: //p')" "Read, Grep, Glob, Bash"
eq "documenter model" "$(tr -d '\r' < "$A/documenter.md" | sed -n 's/^model: //p')" "haiku"
eq "documenter writes documents" "$(tr -d '\r' < "$A/documenter.md" | sed -n 's/^tools: //p')" "Read, Grep, Glob, Edit, Write, Bash"
ok "doctor passes with the sub-agents" bash "$P/harness/bin/doctor.sh"
hasnt "no sub-agent mismatch" ".claude/agents/"
no "role.sh add refuses the name scout" bash "$P/harness/bin/role.sh" add scout "Reads a feature and reports on it, never changes code, used to test names" "every feature that needs it"
has "says reserved" "reserved"
no "role.sh add refuses the name documenter" bash "$P/harness/bin/role.sh" add documenter "Writes documents and reports on them, never changes code, used to test names" "every feature that needs it"
cfg "$P" 'MODEL_LADDER="haiku:medium gpt5:high"'
no "doctor: a bad MODEL_LADDER is a problem" bash "$P/harness/bin/doctor.sh"
has "names MODEL_LADDER" "MODEL_LADDER"
cfg "$P" 'MODEL_LADDER="haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh"' 'DECIDE="sometimes"'
no "doctor: a bad DECIDE is a problem" bash "$P/harness/bin/doctor.sh"
has "names DECIDE" "DECIDE"
cfg "$P" 'DECIDE="advisor"' 'TESTS_AT_ONCE=0'
no "doctor: TESTS_AT_ONCE below 1 is a problem" bash "$P/harness/bin/doctor.sh"
has "names TESTS_AT_ONCE" "TESTS_AT_ONCE"
cfg "$P" 'TESTS_AT_ONCE=2' 'PARALLEL=3'
( cd "$P" && git add -A && git commit -q -m "agents and settings" )
ok "doctor passes with valid team settings" bash "$P/harness/bin/doctor.sh"
for t in "One" "Two" "Three"; do F add "$t" >/dev/null; done
( cd "$P" && git add -A && git commit -q -m "features" )
ok "solo start in team mode" F start F003
ok "doctor with a solo feature in the main folder" bash "$P/harness/bin/doctor.sh"
hasnt "a solo feature is not 'without its worktree'" "without its worktree"
F rollback F003 "fixture" >/dev/null; bash "$P/harness/bin/learn.sh" "fixture: solo start" >/dev/null
printf 'Risk: low\nTouches:\n- src/a.txt\nQuestions: none\n' > "$P/harness/progress/scout_F001.md"
printf 'Risk: low\nTouches:\n- src/b.txt\nQuestions: none\n' > "$P/harness/progress/scout_F002.md"
B plan >/dev/null; sed -i 's/^(TODO: the leader writes.*$/Change the one file./' "$P/harness/progress/batch.md"
ok "check the batch" B check
ok "start F001" F start F001
ok "start F002" F start F002
ok "F002 asks the user (it parks)" F ask F002 business "Which colour?"
F stepup F001 "fixture: findings after the first round" >/dev/null
rm -f "$A/scout.md"
ok "briefing" bash "$P/harness/init.sh" --brief
has "briefing: team line" "Team mode: up to 3"
has "briefing: the open batch" "Open batch B001"
has "briefing: the parked task" "Parked: F002"
has "briefing: the scout is a core sub-agent" "core role(s): scout"
ok "status --json" bash "$P/harness/bin/status.sh" --json
printf '%s' "$OUT" > "$SCR/status10.json"
has "json: team" '"team": {"on": true'
has "json: the batch" '"id": "B001", "checked": true'
has "json: the parked task" '"parked": ["F002"]'
if command -v node >/dev/null 2>&1; then
  ok "status --json parses (node)" node -e "const j = JSON.parse(require('fs').readFileSync(process.argv[1], 'utf8')); if (!j.team.on || j.team.batch.id !== 'B001' || j.team.batch.tasks.length !== 2 || j.team.parked[0] !== 'F002' || j.team.decide !== 'advisor') process.exit(1)" "$SCR/status10.json"
elif command -v powershell.exe >/dev/null 2>&1; then
  ok "status --json parses (PowerShell)" powershell.exe -NoProfile -Command "\$j = Get-Content -Raw '$(cygpath -w "$SCR/status10.json")' | ConvertFrom-Json; if (\$j.team.batch.id -ne 'B001') { exit 1 }"
else echo "  (neither node nor PowerShell: the JSON parse is not checked)"; fi
ok "status" bash "$P/harness/bin/status.sh"
has "status: team line" "team mode"
has "status: parked" "parked: F002"
ok "score" bash "$P/harness/bin/score.sh"
has "score: STEPUPS column" "STEPUPS"
has "score: BATCHES column" "BATCHES"
eq "score counts the step-up" "$(printf '%s\n' "$OUT" | awk 'NR == 1 { for (i = 1; i <= NF; i++) if ($i == "STEPUPS") c = i } NR == 2 { print $c }')" "1"
rm -rf "$P/.worktrees/F001"
ok "doctor with a worktree gone" bash "$P/harness/bin/doctor.sh"
has "warns: in progress without its worktree" "F001 is in progress without its worktree"
fi
if want 11; then
echo "== 11. Upgrade from 1.3.0 (a feature in progress in the main folder, an own always-required role) =="
OLD="$SCR/main130"; mkdir -p "$OLD/brain"
cp -R "$FIX/harness-1.3.0/." "$OLD/" || { echo "copying the 1.3.0 fixture failed" >&2; exit 1; }
printf '# Global lessons\n\n' > "$OLD/brain/lessons.md"
P="$(MKM="$OLD" mkproj "upgrade app")" || exit 1
eq "the fixture starts on 1.3.0" "$(tr -d '\r\n' < "$P/harness/VERSION")" "1.3.0"
bash "$P/harness/bin/role.sh" add security-reviewer "Checks every feature for security problems and reports them, never changes code, use for every feature" "every feature, after the implementer" --always >/dev/null
( cd "$P" && git add -A && git commit -q -m "security reviewer" )
for t in "Big feature" "Two" "Three"; do F add "$t" >/dev/null; done
( cd "$P" && git add -A && git commit -q -m "features" )
ok "a feature in progress in the main folder (1.3.0)" F start F001
before="$(snap)"
ok "dry run of the upgrade" bash "$M/bin/install.sh" "$P" --dry-run
has "lists batch.sh" "harness/bin/batch.sh"
has "lists teamlib.sh" "harness/bin/teamlib.sh"
has "lists the scout role" "roles/scout.md"
has "lists the documenter role" "roles/documenter.md"
eq "the dry run changed nothing" "$(snap)" "$before"
ok "upgrade to the current version" bash "$M/bin/install.sh" "$P" --yes
eq "the project is on the current version" "$(tr -d '\r\n' < "$P/harness/VERSION")" "$(tr -d '\r\n' < "$M/package/harness/VERSION")"
eq "the feature stays in progress" "$(F list | grep '^F001' | awk '{print $2}')" "in_progress"
eq "the added role is kept" "$([ -f "$P/harness/roles/security-reviewer.md" ] && echo yes || echo no)" "yes"
eq "its index row is kept" "$(grep -c '`security-reviewer.md`' "$P/harness/roles/index.md")" "1"
eq "the new roles' rows are merged" "$(grep -c '`scout.md`\|`documenter.md`' "$P/harness/roles/index.md")" "2"
eq "config.sh is not touched" "$(grep -c 'MODEL_LADDER' "$P/harness/config.sh")" "0"
ok "a second run" bash "$M/bin/install.sh" "$P" --dry-run
has "says nothing to change" "Nothing to change"
ok "doctor after the upgrade" bash "$P/harness/bin/doctor.sh"
( cd "$P" && git add -A && git commit -q -m "harness 1.5.0" )
cfgc "$P" 'PARALLEL=3'   # a worktree start needs settings committed (1.3.0 rule)
ok "the main-folder feature still checks under team mode" F check F001
no "a start beside the main-folder feature" F start F002
has "names the running feature" "F001"
no "no plan while it runs" B plan
printf 'Risk: low\nTouches:\n- src/b.txt\nQuestions: none\n' > "$P/harness/progress/scout_F002.md"
printf 'Risk: low\nTouches:\n- src/c.txt\nQuestions: none\n' > "$P/harness/progress/scout_F003.md"
printf '# Batch B001\n\n## F002 — Two\nRisk: low\nFence:\n- src/b.txt\nBrief: Change b.\n\n## F003 — Three\nRisk: low\nFence:\n- src/c.txt\nBrief: Change c.\n\n## Later\n' > "$P/harness/progress/batch.md"
no "batch.sh check refused while the main-folder feature runs" B check
has "names it" "F001"
printf 'Implemented.\n' > "$P/harness/progress/impl_F001.md"; touch -t 200101010000 "$P/harness/progress/impl_F001.md"
printf 'Verdict: PASS\n' > "$P/harness/progress/security-reviewer_F001.md"
F roles F001 security-reviewer >/dev/null; F review F001 APPROVE "ok" >/dev/null; F docs F001 none "no documents" >/dev/null
ok "the main-folder feature finishes under team mode" F done F001 "big feature"
ok "then the batch checks" B check
ok "and its tasks start" F start F002
eq "in their own worktree" "$([ -e "$P/.worktrees/F002/.git" ] && echo yes || echo no)" "yes"
fi
# ---- 1.4.0 review fixes: one section per finding, each with its own fixture ----
TL() { bash -c ". '$P/harness/bin/lib.sh'; . '$P/harness/bin/teamlib.sh'; $1"; }   # run teamlib code in project P
nsc() { awk -F '\t' -v e="$1" -v i="$2" '$2 == e && $3 == i { n++ } END { print n + 0 }' "$P/harness/progress/scores.tsv"; }
two_scouts() { # F001 and F002 touch src/a.txt and src/b.txt
  printf 'Risk: low\nTouches:\n- src/a.txt\nQuestions: none\n' > "$P/harness/progress/scout_F001.md"
  printf 'Risk: low\nTouches:\n- src/b.txt\nQuestions: none\n' > "$P/harness/progress/scout_F002.md"
}
brief_all() { sed -i 's/^(TODO: the leader writes.*$/Change the one file./' "$P/harness/progress/batch.md"; }
finish_ok() { F review "$1" APPROVE "ok" >/dev/null; F roles "$1" none "none" >/dev/null; F docs "$1" none "none" >/dev/null; }

if want 12; then
echo "== 12. A task that joins in a freed seat stays part of the batch =="
P="$(mkproj "seat app")" || exit 1
cfgc "$P" 'PARALLEL=2'
for t in "A" "B" "C"; do F add "$t" >/dev/null; done
n=0; for x in a b c; do n=$((n + 1)); printf 'Risk: low\nTouches:\n- src/%s.txt\nQuestions: none\n' "$x" > "$P/harness/progress/scout_F00$n.md"; done
B plan >/dev/null; brief_all
ok "check F001 and F002" B check
F start F001 >/dev/null 2>&1; F start F002 >/dev/null 2>&1
F ask F001 business "Which colour?" >/dev/null 2>&1
awk '/^## Later/ { print "## F003 — C\nRisk: low\nFence:\n- src/c.txt\nShared:\nBrief:\nChange the one file.\n" } { print }' "$P/harness/progress/batch.md" > "$SCR/b12.md" && cp "$SCR/b12.md" "$P/harness/progress/batch.md"
ok "F003 joins in the parked task's seat" B check
ok "start F003" F start F003
case ",$(cut -d ' ' -f 5 < "$P/harness/progress/.batch" | tr -d '\r')," in *,F003,*) r=yes;; *) r=no;; esac
eq "the batch record lists F003" "$r" "yes"
awk '{ print } /^- src\/b.txt$/ { print "- src/b2.txt" }' "$P/harness/progress/batch.md" > "$SCR/b12b.md" && cp "$SCR/b12b.md" "$P/harness/progress/batch.md"
ok "the batch is checked again after F003 started (an amended fence)" B check
echo b2 > "$P/.worktrees/F002/src/b.txt"; finish_ok F002
ok "done F002" F done F002 "b"
ok "and checked again after a task of the batch is done" B check
fi

if want 13; then
echo "== 13. Document names mean one document in docs batch and in the documenter's report =="
P="$(mkproj "docname app")" || exit 1
printf '# Project index\n' > "$P/INDEX.md"; ( cd "$P" && git add INDEX.md && git commit -q -m "root index" )
cfgc "$P" 'PARALLEL=2'
F add "A" >/dev/null; F add "B" >/dev/null; two_scouts
B plan >/dev/null; brief_all
ok "check the batch" B check
F start F001 >/dev/null 2>&1; F start F002 >/dev/null 2>&1
echo a2 > "$P/.worktrees/F001/src/a.txt"; echo b2 > "$P/.worktrees/F002/src/b.txt"
for i in F001 F002; do F review $i APPROVE "ok" >/dev/null; F roles $i none "none" >/dev/null; done
ok "docs batch with a .md name" F docs F001 batch "architecture.md"
has "a bare .md name is the harness document" "harness/docs/architecture.md"
ok "docs batch with the root index" F docs F002 batch "INDEX.md"
hasnt "the root INDEX.md is not harness/docs/index.md" "harness/docs/"
printf 'Docs to update:\n- architecture: the a.txt change\n' > "$P/harness/progress/impl_F001.md"
ok "done F001" F done F001 "a"
F sync F002 >/dev/null 2>&1
ok "done F002" F done F002 "b"
ok "status for the documentation pass" B
has "points to F001's archived report" "harness/progress/archive/impl_F001.md"
printf 'Verdict: PASS\nUnchanged: architecture.md — nothing to add\nUnchanged: index.md — the harness index needs no row\n' > "$P/harness/progress/documenter_B001.md"
no "close refused: index.md is the harness index, not the root INDEX.md" B close
has "names the root index" "INDEX.md was left to this pass"
hasnt "architecture.md means the same document in both" "architecture.md was left"
printf 'Verdict: PASS\nUnchanged: architecture.md — nothing to add\nUnchanged: INDEX.md — no new document\n' > "$P/harness/progress/documenter_B001.md"
ok "close: each name means the same document in both places" B close
case "$(cat "$P/harness/roles/documenter.md")" in *"harness/progress/archive/impl_"*) r=yes;; *) r=no;; esac
eq "the documenter role reads the archived reports" "$r" "yes"
fi

if want 14; then
echo "== 14. No free test slot: never an attempt, never a refusal, no wait at session start =="
P="$(mkproj "slot wait app")" || exit 1
cfgc "$P" 'PARALLEL=2' 'TESTS_AT_ONCE=1' 'TEST_WAIT=3'
F add "One" >/dev/null
ok "solo start" F start F001
sleep 3600 >/dev/null 2>&1 & HOLDER=$!   # holds the slot until the kill below, however slow the run
mkdir -p "$P/harness/progress/.testslot.1"; echo "$HOLDER" > "$P/harness/progress/.testslot.1/pid"
for k in 1 2 3; do OUT="$(HX_SLOT_WAIT=0 F check F001 2>&1)"; RC=$?; done
eq "check without a slot exits 75" "$RC" "75"
has "says it is not counted" "Not counted as an attempt"
hasnt "counts no attempt" "Attempt 1 of"
hasnt "three runs without a slot are not 'no progress'" "NO PROGRESS"
eq "no attempt recorded" "$(nsc attempt F001)" "0"
finish_ok F001
OUT="$(HX_SLOT_WAIT=0 F done F001 "x" 2>&1)"; RC=$?
eq "done without a slot exits 75" "$RC" "75"
eq "no refusal scored" "$(nsc refused F001)" "0"
eq "F001 is still in progress" "$(grep -c '"id": "F001", "status": "in_progress"' "$P/harness/features.json")" "1"
OUT="$(HX_SLOT_WAIT=1 F test F001 2>&1)"
has "a run that waits for a slot says so" "waiting"
OUT="$(bash "$P/harness/init.sh" 2>&1)"; RC=$?
eq "the briefing runs while every slot is busy" "$RC" "0"
has "and says the tests were not checked" "not checked"
kill "$HOLDER" 2>/dev/null; wait "$HOLDER" 2>/dev/null
OUT="$(bash "$P/harness/init.sh" 2>&1)"
has "with a free slot the briefing runs the tests" "tests pass"
fi

if want 15; then
echo "== 15. A rename counts both its paths (the fence and close) =="
P="$(mkproj "rename app")" || exit 1
cfgc "$P" 'PARALLEL=2'
F add "A" >/dev/null; F add "B" >/dev/null; two_scouts
printf 'Risk: low\nTouches:\n- src/a.txt\n- src/moved/\nQuestions: none\n' > "$P/harness/progress/scout_F001.md"
B plan >/dev/null; brief_all
ok "check the batch" B check
F start F001 >/dev/null 2>&1; F start F002 >/dev/null 2>&1
W1="$P/.worktrees/F001"
echo a2 > "$W1/src/a.txt"; mkdir -p "$W1/src/moved"; git -C "$W1" mv src/c.txt src/moved/c.txt
OUT="$(TL 'branch_files F001')"
has "branch_files lists the path a rename took away" "src/c.txt"
finish_ok F001; finish_ok F002
no "done refused: the rename takes src/c.txt out of the fence" F done F001 "a"
has "names it" "src/c.txt"
eq "main still has src/c.txt" "$([ -f "$P/src/c.txt" ] && echo yes || echo no)" "yes"
git -C "$W1" mv src/moved/c.txt src/c.txt
ok "done F001 once the rename is undone" F done F001 "a"
echo b2 > "$P/.worktrees/F002/src/b.txt"; F sync F002 >/dev/null 2>&1
ok "done F002" F done F002 "b"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
git -C "$P" mv src/c.txt docs/c.md
no "close refused: a staged rename moves src/c.txt into docs" B close
has "names the rename's source" "src/c.txt"
git -C "$P" mv docs/c.md src/c.txt
ok "close" B close
fi

if want 16; then
echo "== 16. Documents left to a pass that ended without the task =="
P="$(mkproj "deferred app")" || exit 1
cfgc "$P" 'PARALLEL=2'
F add "A" >/dev/null; F add "B" >/dev/null; two_scouts
B plan >/dev/null; brief_all
ok "check the batch" B check
F start F001 >/dev/null 2>&1; F start F002 >/dev/null 2>&1
echo b2 > "$P/.worktrees/F002/src/b.txt"
F review F002 APPROVE "ok" >/dev/null; F roles F002 none "none" >/dev/null
ok "F002 leaves architecture to the pass" F docs F002 batch "architecture"
ok "park F002" F park F002 "waits for a design file"
echo a2 > "$P/.worktrees/F001/src/a.txt"; finish_ok F001
ok "done F001" F done F001 "a"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
ok "close without the parked task" B close
ok "resume F002 alone" F start F002
F sync F002 >/dev/null 2>&1
no "done refused: its documents were left to a pass that is over" F done F002 "b"
has "says how to record them" "docs F002 updated"
F docs F002 none "the design file covers it" >/dev/null
ok "done F002 once its documents are recorded again" F done F002 "b"
fi

if want 17; then
echo "== 17. Scout reports in other forms are read the same, and fail closed =="
P="$(mkproj "scout forms app")" || exit 1
cfgc "$P" 'PARALLEL=2'
for t in A B C D E; do F add "$t" >/dev/null; done
printf '# Scout: F001 \342\200\224 A\n- **Risk:** high \342\200\224 changes who may approve\n- Size: small\n- Touches:\n  - src/a.txt \342\200\224 the approval check\n- Docs:\n  - harness/docs/specs/F001.md\n- Shared: e2e-lane\n- Questions: none\n' > "$P/harness/progress/scout_F001.md"
eq "a bulleted Risk: line" "$(TL 'effective_risk F001')" "high"
eq "a bulleted Touches: list ends at the next key" "$(TL 'scout_list F001 Touches' | tr '\n' ' ')" "src/a.txt "
eq "a bulleted Shared: line" "$(TL 'task_claims F001 scout' | grep '^t:' | tr '\n' ' ')" "t:e2e-lane "
eq "a bulleted Questions: none" "$(TL '_scout_questions F001; printf %s "$REPLY"')" ""
printf 'Risk: low\nTouches:\n- src/b.txt\nShared:\n- e2e-lane\n- pnpm-lock.yaml (adds a package)\nQuestions:\n- Which tax rate applies?\n' > "$P/harness/progress/scout_F002.md"
eq "a Shared: list, notes dropped" "$(TL 'task_claims F002 scout' | tr '\n' ' ')" "p:pnpm-lock.yaml p:src/b.txt t:e2e-lane "
eq "a Questions: list" "$(TL '_scout_questions F002; printf %s "$REPLY"')" "Which tax rate applies?"
printf 'Risk: low\nTouches:\n- src/c.txt\nShared: pnpm-lock.yaml (adds a package)\nQuestions: No rule documented for the refund window: which applies?\n' > "$P/harness/progress/scout_F003.md"
eq "an inline Shared: note in brackets is dropped" "$(TL 'task_claims F003 scout' | tr '\n' ' ')" "p:pnpm-lock.yaml p:src/c.txt "
eq "a question that starts with No" "$(TL '_scout_questions F003; printf %s "$REPLY"')" "No rule documented for the refund window: which applies?"
printf 'Risk: low\nTouches:\n- src/c.txt\nShared:\n- e2e-lane\nQuestions: None \342\200\224 the criteria cover it\n' > "$P/harness/progress/scout_F004.md"
eq "None with a note is no question" "$(TL '_scout_questions F004; printf %s "$REPLY"')" ""
printf 'Risk: moderate\nTouches:\n- src/d.txt\nQuestions: None.\n' > "$P/harness/progress/scout_F005.md"
eq "None. is no question" "$(TL '_scout_questions F005; printf %s "$REPLY"')" ""
ok "plan" B plan
brief_all
no "check refuses a Risk: line it cannot read" B check
has "names the task and the line" "F005: its scout report"
printf 'Risk: low\nTouches:\n- src/d.txt\nShared:\n- e2e-lane\nQuestions: None.\n' > "$P/harness/progress/scout_F005.md"
ok "plan again" B plan
has "F005 waits: F004 already uses e2e-lane" "overlaps F004: e2e-lane"
fi

if want 18; then
echo "== 18. A folder in SHARED, HIGH_RISK or DOC_PATHS ends in / =="
P="$(mkproj "folder app")" || exit 1
ok "doctor with the defaults" bash "$P/harness/bin/doctor.sh"
cfg "$P" 'HIGH_RISK="src"'
no "doctor: a HIGH_RISK folder without /" bash "$P/harness/bin/doctor.sh"
has "gives the folder form" "src/"
cfg "$P" 'HIGH_RISK="src/"' 'SHARED="docs e2e-lane"'
no "doctor: a SHARED name that is a folder" bash "$P/harness/bin/doctor.sh"
has "gives the folder form" "docs/"
cfg "$P" 'SHARED="docs/ e2e-lane"' 'DOC_PATHS="*.md docs"'
no "doctor: a DOC_PATHS folder without /" bash "$P/harness/bin/doctor.sh"
cfg "$P" 'DOC_PATHS="*.md docs/"'
ok "doctor once folders end in /" bash "$P/harness/bin/doctor.sh"
fi

if want 19; then
echo "== 19. The documentation pass never commits instruction or agent files =="
P="$(mkproj "instructions app")" || exit 1
cfgc "$P" 'PARALLEL=2'
F add "A" >/dev/null; F add "B" >/dev/null; two_scouts
B plan >/dev/null; brief_all
ok "check the batch" B check
F start F001 >/dev/null 2>&1; F start F002 >/dev/null 2>&1
echo a2 > "$P/.worktrees/F001/src/a.txt"; echo b2 > "$P/.worktrees/F002/src/b.txt"
finish_ok F001; finish_ok F002
ok "done F001" F done F001 "a"
F sync F002 >/dev/null 2>&1
ok "done F002" F done F002 "b"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
printf 'Batch notes.\n' > "$P/docs/notes.md"
printf '\nA draft rule.\n' >> "$P/AGENTS.md"
printf '\nA draft step.\n' >> "$P/harness/roles/reviewer.md"
mkdir -p "$P/.claude/agents" "$P/apps/web"; printf 'notes\n' > "$P/.claude/agents/notes.md"; printf '# Web rules\n' > "$P/apps/web/CLAUDE.md"
no "close refused: instruction and agent files are not documentation" B close
has "lists AGENTS.md" "AGENTS.md"
has "lists the role file" "harness/roles/reviewer.md"
has "lists the sub-agent file" ".claude/agents/notes.md"
has "lists a nested CLAUDE.md" "apps/web/CLAUDE.md"
hasnt "the real document is not refused" "docs/notes.md"
( cd "$P" && git checkout -q -- AGENTS.md harness/roles/reviewer.md ); rm -rf "$P/.claude/agents/notes.md" "$P/apps"
ok "close once they are gone" B close
has "commits the document" "docs/notes.md"
fi

if want 20; then
echo "== 20. The plan gives each task its own documents; shared ones go to the pass =="
P="$(mkproj "docs fence app")" || exit 1
printf '# Project index\n' > "$P/INDEX.md"; ( cd "$P" && git add INDEX.md && git commit -q -m "root index" )
cfgc "$P" 'PARALLEL=2' 'SHARED="INDEX.md"'
F add "A" >/dev/null; F add "B" >/dev/null
printf 'Risk: low\nTouches:\n- src/a.txt\nDocs:\n- harness/docs/specs/F001.md\n- architecture\n- INDEX.md\nQuestions: none\n' > "$P/harness/progress/scout_F001.md"
printf 'Risk: low\nTouches:\n- src/b.txt\nDocs:\n- harness/docs/architecture.md\nQuestions: none\n' > "$P/harness/progress/scout_F002.md"
ok "plan" B plan
eq "F001's fence has its own spec, not the shared documents" "$(TL '_md_get "$BATCH" F001 Fence list; printf %s "$REPLY"' | tr '\n' ' ')" "harness/docs/specs/F001.md src/a.txt "
eq "F002's fence leaves the shared document to the pass" "$(TL '_md_get "$BATCH" F002 Fence list; printf %s "$REPLY"' | tr '\n' ' ')" "src/b.txt "
case "$(cat "$P/harness/progress/batch.md")" in *"harness/docs/architecture.md"*) r=yes;; *) r=no;; esac
eq "the plan names the document left to the pass" "$r" "yes"
brief_all
ok "the plan it wrote passes check" B check
F start F001 >/dev/null 2>&1
W1="$P/.worktrees/F001"; mkdir -p "$W1/harness/docs/specs"
echo a2 > "$W1/src/a.txt"; printf '# F001\nThe a.txt change.\n' > "$W1/harness/docs/specs/F001.md"
F review F001 APPROVE "ok" >/dev/null; F roles F001 none "none" >/dev/null
F docs F001 batch "architecture INDEX.md" >/dev/null
ok "done F001 with its own spec in the fence" F done F001 "a"
fi

if want 21; then
echo "== 21. A parked task holds no seat; a resume and a start beside high risk are checked =="
P="$(mkproj "seat rules app")" || exit 1
cfgc "$P" 'PARALLEL=2'
for t in "A" "B" "C"; do F add "$t" >/dev/null; done
n=0; for x in a b c; do n=$((n + 1)); printf 'Risk: low\nTouches:\n- src/%s.txt\nQuestions: none\n' "$x" > "$P/harness/progress/scout_F00$n.md"; done
B plan >/dev/null; brief_all
ok "check F001 and F002" B check
F start F001 >/dev/null 2>&1; F start F002 >/dev/null 2>&1
ok "park F001 by hand" F park F001 "waits for a design file"
awk '/^## Later/ { print "## F003 — C\nRisk: low\nFence:\n- src/a.txt\n- src/c.txt\nShared:\nBrief:\nChange the files.\n" } { print }' "$P/harness/progress/batch.md" > "$SCR/b22.md" && cp "$SCR/b22.md" "$P/harness/progress/batch.md"
ok "a task parked by hand holds no seat and no fence" B check
ok "start F003 in its seat" F start F003
echo b2 > "$P/.worktrees/F002/src/b.txt"; finish_ok F002
ok "done F002" F done F002 "b"
no "resume refused while a task started meanwhile claims its files" F start F001
has "names that task" "F003"
P="$(mkproj "alone app")" || exit 1
cfgc "$P" 'PARALLEL=2'
F add "A" >/dev/null; F add "B" >/dev/null; two_scouts
printf 'Risk: medium\nTouches:\n- src/b.txt\nQuestions: none\n' > "$P/harness/progress/scout_F002.md"   # a low task may start beside a high one
B plan >/dev/null; brief_all
ok "check the batch" B check
ok "start F001" F start F001
F risk F001 high "fixture: found a token check" >/dev/null
no "no start beside a task that became high risk" F start F002
has "names the alone rule" "runs alone"
fi

if want 22; then
echo "== 22. PARALLEL=1: the briefing asks for no team-mode helpers =="
P="$(mkproj "brief app")" || exit 1
mkdir -p "$P/.claude/agents"
for r in implementer reviewer arbiter; do printf -- '---\nname: %s\n---\n' "$r" > "$P/.claude/agents/$r.md"; done
OUT="$(bash "$P/harness/init.sh" 2>&1)"
hasnt "no request to register scout or documenter" "SUB-AGENTS NOT REGISTERED"
cfg "$P" 'PARALLEL=2'
OUT="$(bash "$P/harness/init.sh" 2>&1)"
has "team mode asks for them" "core role(s): scout"
fi

# ---- 1.5.0: queued resources, shared files, models, high risk, specialists, upgrade, profile ----
# mkscout <id> <risk> "<touches>" [shared items] — a scout report in project P.
mkscout() { local t; { printf 'Risk: %s\nTouches:\n' "$2"; for t in $3; do printf -- '- %s\n' "$t"; done; printf 'Shared: %s\nQuestions: none\n' "${4:-none}"; } > "$P/harness/progress/scout_$1.md"; }
words() { tr -s ' \n' '\n\n' | grep -v '^$' | LC_ALL=C sort | tr '\n' ' '; }   # stdin as sorted words
yes_no() { if "$@" >/dev/null 2>&1; then echo yes; else echo no; fi; }
poll() { local n=0; until "$@" >/dev/null 2>&1; do [ "$n" -ge 400 ] && return 1; sleep 0.2; n=$((n + 1)); done; }   # until the command succeeds (80 s or more)
reviewed() { F review "$1" APPROVE "ok" >/dev/null; F docs "$1" none "none" >/dev/null; }   # all but the roles record
save() { ( cd "$P" && git add -A && git commit -q -m "${1:-fixture}" ) >/dev/null 2>&1; return 0; }

if want 23; then
echo "== 23. SERIAL_RESOURCES queue inside one batch; SHARED_FILES and unknown names block =="
P="$(mkproj "claims app")" || exit 1
printf 'FROM x\n' > "$P/Dockerfile"; save "dockerfile"
cfgc "$P" 'PARALLEL=6' 'SHARED_FILES="Makefile src/shared/"' 'SERIAL_RESOURCES="e2e-lane db-lane"'
for t in A B C D E G H; do F add "$t" >/dev/null; done
mkscout F001 low "src/a.txt" "Makefile e2e-lane"; mkscout F002 low "src/b.txt" Makefile
mkscout F003 low "src/shared/x.txt"; mkscout F004 low "src/shared/y.txt"
mkscout F005 low "src/c.txt" gpu-lane; mkscout F006 low "src/d.txt" gpu-lane; mkscout F007 low "src/e.txt" e2e-lane
eq "is_serial: a listed resource" "$(TL 'is_serial e2e-lane && echo yes || echo no')" "yes"
eq "is_serial: an unknown name" "$(TL 'is_serial gpu-lane && echo yes || echo no')" "no"
mkscout F009 low "src/z.txt" "Dockerfile Makefile db-lane nosuch"
eq "bare names: a shared or existing file is a path, others are resources" "$(TL 'task_claims F009 scout' | words)" "p:Dockerfile p:Makefile p:src/z.txt t:db-lane t:nosuch "
rm -f "$P/harness/progress/scout_F009.md"
ok "plan" B plan
eq "plan keeps the queued pair, drops the blocked ones" "$(TL batch_tasks | words)" "F001 F003 F005 F007 "
LATER="$(sed -n '/^## Later/,$p' "$P/harness/progress/batch.md")"
case "$LATER" in *"F002"*"overlaps F001: Makefile"*) pass;; *) fail "F002 is later: the same Makefile" "$LATER";; esac
case "$LATER" in *"F004"*"overlaps F003"*) pass;; *) fail "F004 is later: one shared folder" "$LATER";; esac
case "$LATER" in *"F006"*"overlaps F005: gpu-lane"*) pass;; *) fail "F006 is later: an unknown name" "$LATER";; esac
brief_all
mkscout F007 low "src/e.txt" Makefile
no "check refuses the same bare Makefile" B check
has "names the pair" "F001 and F007 overlap"; has "names the file" "Makefile"
mkscout F007 low "src/e.txt" src/shared/y.txt
no "check refuses two files in one shared folder" B check
has "names that pair" "F003 and F007 overlap"; has "names the folder" "src/shared/"
mkscout F007 low "src/e.txt" gpu-lane
no "check refuses an unknown name two tasks use" B check
has "names the unknown resource" "F005 and F007 overlap: gpu-lane"
has "says how to queue it instead" "SERIAL_RESOURCES in harness/config.sh"
mkscout F007 low "src/e.txt" e2e-lane
ok "check allows the same serial resource" B check
has "check prints the queue line" "  F001 and F007 both use e2e-lane: its runs queue, one at a time (bash harness/bin/feature.sh serial <id> e2e-lane -- <command>)"
hasnt "no queue line for a pair that shares nothing" "F001 and F003 both use"
eq "_serial_both names it" "$(TL '_serial_both F001 F007 plan && printf %s "$REPLY"')" "e2e-lane"
eq "_serial_both: nothing in common" "$(TL '_serial_both F001 F003 plan; echo "$?[$REPLY]"')" "1[]"
ok "start F001" F start F001
mkscout F007 low "src/e.txt" Makefile   # the plan is unchanged: only start sees this
no "start refuses a shared file a running task has" F start F007
has "start names the file" "Makefile"
mkscout F007 low "src/e.txt" gpu-lane; ok "start F005" F start F005
no "start refuses an unknown name a running task has" F start F007
has "start names the name" "gpu-lane"
mkscout F007 low "src/e.txt" e2e-lane
ok "start allows the same serial resource" F start F007
rm -f "$P/harness/progress/scout_F006.md"
ok "status while the batch runs" B
has "says scouts may run ahead" "may run now"
ok "scouts" B scouts
has "scouts lists SHARED_FILES" "Shared files (SHARED_FILES): Makefile src/shared/"
has "scouts lists SERIAL_RESOURCES" "serial resources (SERIAL_RESOURCES): e2e-lane db-lane"
has "scouts lists HIGH_RISK" "high-risk paths (HIGH_RISK): none"
fi

if want 24; then
echo "== 24. Settings: an older SHARED, the safe fallbacks, the new template =="
P="$(mkproj "legacy app")" || exit 1
C="$P/harness/config.sh"; cp "$C" "$SCR/c24"; printf 'all:\n' > "$P/Makefile"
two() { TL 'printf "%s" "$SHARED_FILES"' | words; printf '| '; TL 'printf "%s" "$SERIAL_RESOURCES"' | words; }
cfg "$P" 'SHARED="src/ pnpm-lock.yaml Makefile docs e2e-lane test-db"'
eq "SHARED: paths and existing names are files, the rest queue" "$(two)" "Makefile docs pnpm-lock.yaml src/ | e2e-lane test-db "
eq "SHARED itself is unchanged" "$(TL 'printf %s "$SHARED"')" "src/ pnpm-lock.yaml Makefile docs e2e-lane test-db"
eq "classify_shared twice adds nothing" "$(TL 'a="$SHARED_FILES|$SERIAL_RESOURCES"; classify_shared; [ "$a" = "$SHARED_FILES|$SERIAL_RESOURCES" ] && echo same')" "same"
cfg "$P" 'SHARED_FILES="src/ INDEX.md"' 'SERIAL_RESOURCES="e2e-lane gpu"'
eq "it adds to the two new settings, without duplicates" "$(two)" "INDEX.md Makefile docs pnpm-lock.yaml src/ | e2e-lane gpu test-db "
sed 's/$/\r/' "$C" > "$SCR/c24crlf" && cp "$SCR/c24crlf" "$C"
eq "a CRLF config reads the same" "$(two)" "INDEX.md Makefile docs pnpm-lock.yaml src/ | e2e-lane gpu test-db "
eq "a CRLF config: is_serial" "$(TL 'is_serial test-db && is_serial gpu && echo yes')" "yes"
cp "$SCR/c24" "$C"; cfg "$P" 'SHARED="*.txt db/*.sql"'
eq "wildcards are never expanded" "$(cd "$P/src" && two)" "*.txt db/*.sql | "
cp "$SCR/c24" "$C"
mkscout F001 low "src/a.txt" e2e-lane; mkscout F002 low "src/b.txt" e2e-lane
eq "an unknown name blocks" "$(TL 'claims_clash F001 F002 scout')" "e2e-lane"
cfg "$P" 'SHARED="e2e-lane"'
eq "a name in the older SHARED queues" "$(TL 'claims_clash F001 F002 scout || echo "no clash"')" "no clash"
M24='echo "$SECURITY_REVIEW_MODE $REVIEW_GRANULARITY $DOC_PASS_MODE"'; OLD24="every_task per_task per_batch"; NEW24="high_risk_or_pr final_check per_pr"
cp "$FIX/harness-1.5.0-early/package/harness/config.sh" "$SCR/c24v5"; cp "$SCR/c24v5" "$C"
eq "a 1.5.0 config.sh without the three modes keeps the strict ones" "$(TL "$M24")" "$OLD24"
sed 's/$/\r/' "$SCR/c24v5" > "$C"
eq "so does one with Windows line endings" "$(TL "$M24")" "$OLD24"
printf 'REVIEW_GRANULARITY="risk_based"\r\n' >> "$C"
eq "a line that is there wins" "$(TL "$M24")" "every_task risk_based per_batch"
cp "$SCR/c24v5" "$C"; cfg "$P" 'SECURITY_REVIEW_MODE="high_risk_or_pr"' 'DOC_PASS_MODE="per_pr"'
eq "so do the other two" "$(TL "$M24")" "high_risk_or_pr per_task per_pr"
S24='echo "$PARALLEL $AGENTS_AT_ONCE $MIN_PARALLEL_FANOUT $TESTS_AT_ONCE $SERIAL_WAIT [$SHARED_FILES] [$SERIAL_RESOURCES] [$PROFILE]"'
sed 's|^SHARED=""|SHARED="db/migrations/ test-db"|' "$FIX/harness-1.4.0/package/harness/config.sh" > "$C"
eq "a 1.4.0 config.sh keeps its settings" "$(TL "$S24")" "1 5 5 1 1800 [db/migrations/] [test-db] []"
eq "a 1.4.0 config.sh keeps the strict modes" "$(TL "$M24")" "$OLD24"
grep -v -e '^PARALLEL=' -e '^TESTS_AT_ONCE=' -e '^AGENTS_AT_ONCE=' -e '^SHARED=' "$C" > "$SCR/c24old"; cp "$SCR/c24old" "$C"
eq "a config.sh without PARALLEL and TESTS_AT_ONCE keeps 1" "$(TL "$S24")" "1 12 5 1 1800 [] [] []"
ok "team mode stays off there" B
has "says off" "Team mode is off"
rm -f "$C"
eq "no config.sh: the new defaults" "$(TL "$S24")" "5 12 5 3 1800 [] [] []"
eq "no config.sh: the lean modes" "$(TL "$M24")" "$NEW24"
P="$(RAWCFG=1 mkproj "fresh app")" || exit 1
eq "a fresh install" "$(TL "$S24")" "5 12 5 3 1800 [] [] []"
eq "a fresh install has the lean modes" "$(TL "$M24")" "$NEW24"
eq "the template has the new settings" "$(grep -c -e '^PARALLEL=5' -e '^AGENTS_AT_ONCE=12' -e '^MIN_PARALLEL_FANOUT=5' -e '^TESTS_AT_ONCE=3' -e '^SHARED_FILES=""' -e '^SERIAL_RESOURCES=""' -e '^SERIAL_WAIT=1800' -e '^PROFILE=""' -e '^ARBITER_EFFORT=""' \
  -e '^SECURITY_REVIEW_MODE="high_risk_or_pr"' -e '^REVIEW_GRANULARITY="final_check"' -e '^DOC_PASS_MODE="per_pr"' "$P/harness/config.sh")" "12"
eq "SHARED left the template" "$(grep -c '^SHARED=' "$P/harness/config.sh")" "0"
ok "doctor on a fresh install" bash "$P/harness/bin/doctor.sh"
cp "$P/harness/config.sh" "$SCR/c24new"
for x in 'SECURITY_REVIEW_MODE high_risk_or_pr every_task' 'DOC_PASS_MODE per_pr per_batch'; do
  set -- $x
  cfg "$P" "$1=\"$3\""; ok "doctor accepts $1=$3" bash "$P/harness/bin/doctor.sh"
  cfg "$P" "$1=\"maybe\""; no "doctor refuses an unknown $1" bash "$P/harness/bin/doctor.sh"
  has "doctor says why" "$1 in harness/config.sh must be \"$2\" or \"$3\" (it is 'maybe')"
  cp "$SCR/c24new" "$P/harness/config.sh"
done
for v in per_task risk_based; do   # REVIEW_GRANULARITY has three values (final_check is the template's)
  cfg "$P" "REVIEW_GRANULARITY=\"$v\""; ok "doctor accepts REVIEW_GRANULARITY=$v" bash "$P/harness/bin/doctor.sh"
  cp "$SCR/c24new" "$P/harness/config.sh"
done
cfg "$P" 'REVIEW_GRANULARITY="maybe"'; no "doctor refuses an unknown REVIEW_GRANULARITY" bash "$P/harness/bin/doctor.sh"
has "doctor names the setting" "REVIEW_GRANULARITY in harness/config.sh must be"; has "doctor names the value" "(it is 'maybe')"
cp "$SCR/c24new" "$P/harness/config.sh"
fi

if want 25; then
echo "== 25. feature.sh serial: one run at a time per resource =="
P="$(mkproj "serial app")" || exit 1
cfgc "$P" 'PARALLEL=3' 'SERIAL_RESOURCES="lane-a lane-b"' 'LOCK_WAIT=15'
for t in A B C; do F add "$t" >/dev/null; done
two_scouts; B plan >/dev/null; brief_all
ok "check the batch" B check
ok "start F001" F start F001; ok "start F002" F start F002
W1="$P/.worktrees/F001"; LOG="$SCR/ser25.log"; GO="$SCR/ser25.go"; FS="$P/harness/bin/feature.sh"
Z() { HX_SLOT_WAIT="${SW:-120}" F serial "$@"; }   # bounded: a lock that is never freed fails the test instead of hanging it
held() { [ -d "$P/harness/progress/.serial.$1.1" ] && echo held || echo free; }
cat > "$SCR/hold.sh" <<'EOS'
#!/usr/bin/env bash
# hold.sh <tag> <log> <release file> — log the start, wait for the file, log the end
echo "start $1"; echo "start $1" >> "$2"; n=0
while [ ! -f "$3" ] && [ "$n" -lt 900 ]; do sleep 0.2; n=$((n + 1)); done
echo "end $1" >> "$2"
EOS
cat > "$SCR/nest.sh" <<'EOS'
#!/usr/bin/env bash
# nest.sh <feature.sh> <resource> <its lock> <the outer lock> — a serial call from inside a serial run
bash "$1" serial F001 "$2" -- test -d "$3" && echo "inner ran under its lock"
[ -d "$4" ] && echo "outer still held"
EOS
eq "serial_prefix" "$(TL 'p="$(serial_prefix lane-a)"; echo "${p#"$HARNESS_DIR"/}"')" "progress/.serial.lane-a"
eq "take_slot: up to <count> folders, then none" "$(TL 'p="$HARNESS_DIR/progress/.t25"; a="$(take_slot "$p" 2 0)"; b="$(take_slot "$p" 2 0)"; take_slot "$p" 2 0 >/dev/null; r=$?; echo "${a##*/} ${b##*/} $r"; rm -rf "$p".*')" ".t25.1 .t25.2 1"
before="$(cksum < "$P/harness/progress/scores.tsv")"
ok "several arguments run as given" Z F001 lane-a -- printf '<%s>' "a  b" 'c*'
has "arguments are not split or expanded" "<a  b><c*>"
ok "one argument is a shell command" Z F001 lane-a -- 'echo "x  y" > marker.txt && echo made'
has "its output is shown" "made"
eq "it ran in the feature's worktree" "$(cat "$W1/marker.txt" 2>/dev/null) $(yes_no test -f "$P/marker.txt")" "x  y no"
rm -f "$W1/marker.txt"
ok "called from inside the worktree" bash -c "cd '$W1' && HX_SLOT_WAIT=60 bash harness/bin/feature.sh serial F001 lane-a -- 'echo in > marker2.txt'"
eq "same folder" "$(yes_no test -f "$W1/marker2.txt")" "yes"; rm -f "$W1/marker2.txt"
eq "no lock inside the worktree" "$(ls -d "$W1"/harness/progress/.serial.* 2>/dev/null | wc -l | tr -d ' ')" "0"
eq "released after a success" "$(held lane-a)" "free"
no "a failing command fails" Z F001 lane-a -- 'exit 7'; eq "its exit code is passed on" "$RC" "7"
no "a failing command with arguments" Z F001 lane-a -- bash -c 'exit 9'; eq "that exit code too" "$RC" "9"
eq "released after a failure" "$(held lane-a)" "free"
eq "no attempt, no score" "$(cksum < "$P/harness/progress/scores.tsv")" "$before"
eq "the runs are in the event log" "$(yes_no grep -q 'feature_serial' "$P/harness/progress/events.log")" "yes"

# Two features, one resource; another resource and the harness state stay free meanwhile.
rm -f "$GO"; : > "$LOG"
Z F001 lane-a -- bash "$SCR/hold.sh" A "$LOG" "$GO" > "$SCR/ser25.a" 2>&1 & pa=$!
ok "the first run starts" poll grep -q '^start A$' "$LOG"
ok "its output streams while it runs" poll grep -q '^start A$' "$SCR/ser25.a"
eq "its lock is held" "$(held lane-a)" "held"
Z F002 lane-a -- bash "$SCR/hold.sh" B "$LOG" "$GO" > "$SCR/ser25.b" 2>&1 & pb=$!
ok "the second run says it waits" poll grep -qi 'wait' "$SCR/ser25.b"
ok "another resource runs at the same time" Z F002 lane-b -- bash "$SCR/hold.sh" C "$LOG" "$P/test.sh"
SW=0 no "a busy resource with HX_SLOT_WAIT=0" Z F002 lane-a -- echo ran
eq "gives exit 75" "$RC" "75"; has "says no free" "no free"
eq "no state lock during a long run" "$(yes_no test -d "$P/harness/progress/.lock")" "no"
ok "a state command works meanwhile" F risk F001 low "fixture: while a serial run is on"
touch "$GO"
wait $pa; eq "the first run ends well" "$?" "0"
wait $pb; eq "the second run ends well" "$?" "0"
eq "the runs never overlapped" "$(tr '\n' ' ' < "$LOG")" "start A start C end C end A start B end B "
eq "both locks are released" "$(held lane-a) $(held lane-b)" "free free"

# An owner that is gone: four waiters see it at once, and still run one at a time.
L25="$P/harness/progress/.serial.lane-a.1"
mkdir -p "$L25"; echo 999999 > "$L25/pid"; : > "$LOG"; ps25=""
for k in 1 2 3 4; do Z "F00$((k % 2 + 1))" lane-a -- "echo 'start $k' >> '$LOG'; sleep 0.5; echo 'end $k' >> '$LOG'" >/dev/null 2>&1 & ps25="$ps25 $!"; done
r=0; for k in $ps25; do wait "$k" || r=1; done
eq "a dead owner is taken over, every waiter runs" "$r" "0"
eq "one at a time after the takeover (runs, overlaps)" "$(awk '$1 == "start" { if (o != "") bad = 1; o = $2; n++ } $1 == "end" { if (o != $2) bad = 1; o = "" } END { print n + 0, bad + 0 }' "$LOG")" "4 0"
mkdir -p "$L25"; SW=60 ok "a lock that stays without an owner is taken over" Z F001 lane-a -- echo ran
has "and the command ran" "ran"; eq "then released" "$(held lane-a)" "free"

SW=5 ok "a nested call for the same resource" Z F001 lane-a -- bash "$SCR/nest.sh" "$FS" lane-a "$L25" "$L25"
has "runs directly" "inner ran under its lock"; has "and leaves the lock to the outer run" "outer still held"
SW=5 ok "a nested call for another resource" Z F001 lane-a -- bash "$SCR/nest.sh" "$FS" lane-b "$P/harness/progress/.serial.lane-b.1" "$L25"
has "takes that lock too" "inner ran under its lock"
eq "all released" "$(held lane-a) $(held lane-b)" "free free"

# Tests that need the resource themselves, and find it busy: not a failed attempt.
cfgc "$P" "TEST_COMMAND='HX_SLOT_WAIT=0 bash harness/bin/feature.sh serial F001 lane-a -- echo inside'"
no "check while the resource its tests need is busy" Z F002 lane-a -- env -u HX_SERIAL_HELD bash "$P/harness/bin/feature.sh" check F001
eq "gives exit 75" "$RC" "75"; has "says no free" "no free lane-a"
ok "check once it is free" F check F001; has "passes" "PASS"
eq "no attempt counted" "$(nsc attempt F001)" "0"; eq "no lock made in the worktree" "$(ls -d "$W1"/harness/progress/.serial.* 2>/dev/null | wc -l | tr -d ' ')" "0"

refused() { no "$1" Z "${@:3}"; eq "$1: exit 1" "$RC" "1"; has "$1: says why" "$2"; hasnt "$1: the command did not run" "RAN-IT"; }
refused "an unknown resource" "SERIAL_RESOURCES" F001 lane-x -- 'echo RAN-""IT'
refused "no --" "--" F001 lane-a 'echo RAN-""IT'
refused "no command" "--" F001 lane-a --
refused "a pending feature" "F003" F003 lane-a -- 'echo RAN-""IT'
refused "an unknown feature" "F099" F099 lane-a -- 'echo RAN-""IT'
eq "no attempt and no refusal scored" "$(nsc attempt F001) $(nsc attempt F002) $(nsc refused F001)" "0 0 0"
P="$(mkproj "serial solo")" || exit 1
cfg "$P" 'SERIAL_RESOURCES="lane-a"'
F add "A" >/dev/null; F start F001 >/dev/null 2>&1
ok "one feature at a time: serial works too" Z F001 lane-a -- 'echo in > marker.txt'
eq "in the project folder" "$(yes_no test -f "$P/marker.txt")" "yes"
fi

if want 26; then
echo "== 26. Models: the rungs of every helper =="
P="$(mkproj "ladder app")" || exit 1
for t in Low Medium High New; do F add "$t" >/dev/null; done
mkscout F001 low "src/a.txt"; mkscout F002 medium "src/b.txt"; mkscout F003 high "src/c.txt"
bash "$P/harness/bin/role.sh" add security-reviewer "Checks features for security problems and reports them, never changes code, use when asked" "features that touch logins" --no-subagent >/dev/null
bash "$P/harness/bin/role.sh" add ui-checker "Checks the screens of a feature and reports problems, never changes code, use when asked" "features that change screens" --no-subagent --model opus >/dev/null
full() { eq "$1 $2" "$(F model "$1" "$2" 2>&1)" "$3"; }
short() { eq "$1 $2${4:+ ($4)}" "$(F model "$1" "$2" 2>&1 | sed 's/ (.*$//')" "$3"; }
R1="model=haiku effort=medium rung=1/5"; R2="model=sonnet effort=medium rung=2/5"; R3="model=sonnet effort=high rung=3/5"
R4="model=opus effort=high rung=4/5"; R5="model=opus effort=xhigh rung=5/5"
short F004 scout "$R1" "first report"; short F001 scout "$R2" "its report exists"
short F001 documenter "$R1" "no batch"
printf 'B001 0 none 0 F001\n' > "$P/harness/progress/.batch"
short F001 documenter "$R1" "open batch, first pass"
printf 'Verdict: FINDINGS (1)\n' > "$P/harness/progress/documenter_B001.md"
short F001 documenter "$R2" "a second pass"
rm -f "$P/harness/progress/.batch" "$P/harness/progress/documenter_B001.md"
full F001 implementer "$R2 (risk low, step-ups 0)"; full F002 implementer "$R2 (risk medium, step-ups 0)"; full F003 implementer "$R4 (risk high, step-ups 0)"
full F001 reviewer "$R3 (risk low, step-ups 0)"; full F002 reviewer "$R3 (risk medium, step-ups 0)"; full F003 reviewer "$R4 (risk high, step-ups 0)"
short F001 test-reviewer "$R3"; short F003 test-reviewer "$R4"
for r in db-reviewer security-reviewer; do for i in F001 F002 F003; do short $i $r "$R4"; done; done
short F001 ui-checker "$R4" "its own model is a floor"
short F001 arbiter "model=opus effort=high"
step() { printf '2026-01-01\t%s\t%s\tx\n' "$2" "$1" >> "$P/harness/progress/scores.tsv"; }
step F002 start; step F003 start
step F002 stepup
full F002 implementer "$R3 (risk medium, step-ups 1)"; short F002 reviewer "$R3" "one step-up"; short F002 arbiter "model=opus effort=xhigh" "one step-up"
step F002 reject
short F002 implementer "$R4" "two"; short F002 reviewer "$R4" "two"; short F002 test-reviewer "$R4" "two"; short F002 security-reviewer "$R4" "two"
step F002 stepup
short F002 implementer "$R5" "three"; short F002 reviewer "$R4" "never above 4 unless high risk"; short F002 test-reviewer "$R4" "never above 4 unless high risk"
short F002 db-reviewer "$R5" "follows the implementer"; short F002 security-reviewer "$R5" "follows the implementer"
step F003 reject
short F003 implementer "$R5" "one REJECT"; short F003 reviewer "$R5" "one REJECT"; short F003 arbiter "model=opus effort=xhigh" "one REJECT"
cp "$P/harness/config.sh" "$SCR/c26"
cfg "$P" 'ARBITER_EFFORT="max"'; short F001 arbiter "model=opus effort=max" "ARBITER_EFFORT"; short F003 arbiter "model=opus effort=max" "ARBITER_EFFORT wins"
cp "$SCR/c26" "$P/harness/config.sh"; cfg "$P" 'MODEL_LADDER="sonnet:medium sonnet:high opus:high"'
short F004 scout "model=sonnet effort=medium rung=1/3" "no haiku"; short F001 implementer "model=sonnet effort=medium rung=1/3" "no haiku"
short F001 reviewer "model=sonnet effort=high rung=2/3" "no haiku"; short F003 implementer "model=opus effort=high rung=3/3" "no haiku"
short F001 db-reviewer "model=opus effort=high rung=3/3" "no haiku"
cfg "$P" 'MODEL_LADDER="haiku:medium opus:high"'
short F004 scout "model=haiku effort=medium rung=1/2" "two rungs"
for r in implementer reviewer security-reviewer; do short F001 $r "model=opus effort=high rung=2/2" "two rungs"; done
cfg "$P" 'MODEL_LADDER="haiku:medium sonnet:medium"'
for r in implementer reviewer db-reviewer; do short F001 $r "model=sonnet effort=medium rung=2/2" "no opus"; done
cp "$SCR/c26" "$P/harness/config.sh"
stubs() { TL 'echo "$(stub_model scout):$(stub_effort scout) $(stub_model documenter):$(stub_effort documenter) $(stub_model arbiter):$(stub_effort arbiter)"'; }
eq "stubs" "$(stubs)" "haiku:medium haiku:medium opus:high"
cfg "$P" 'ARBITER_EFFORT="xhigh"' 'MODEL_LADDER="sonnet:high opus:high"'
eq "stubs follow the settings" "$(stubs)" "sonnet:high sonnet:high opus:xhigh"
cp "$SCR/c26" "$P/harness/config.sh"
ok "write the sub-agent files" bash "$P/harness/bin/role.sh" subagent --all
for x in db-reviewer:opus:high test-reviewer:sonnet:high sanity-checker:sonnet:high arbiter:opus:high; do
  r="${x%%:*}"; eq "sub-agent $r" "$r:$(tr -d '\r' < "$P/.claude/agents/$r.md" 2>/dev/null | sed -n -e 's/^model: //p' -e 's/^effort: //p' | tr '\n' ' ' | sed -e 's/ $//' -e 's/ /:/')" "$x"
done
fi

if want 27; then
echo "== 27. HIGH_RISK: one high-risk task beside low ones, never beside another; wildcards =="
ALONE="(only low-risk tasks may run beside it)"
P="$(mkproj "risk app")" || exit 1
printf 'four\n' > "$P/src/d.txt"; save "d"
cfgc "$P" 'PARALLEL=4'
for t in A B C D; do F add "$t" >/dev/null; done
mkscout F001 low "src/a.txt"; mkscout F002 high "src/b.txt"; mkscout F003 low "src/c.txt"; mkscout F004 high "src/d.txt"
ok "plan" B plan
eq "plan adds one high task to the low ones" "$(TL batch_tasks | words)" "F001 F002 F003 "
LATER="$(sed -n '/^## Later/,$p' "$P/harness/progress/batch.md")"
case "$LATER" in *"F004"*"high risk"*) pass;; *) fail "the second high task is later" "$LATER";; esac
brief_all; cp "$P/harness/progress/batch.md" "$SCR/b27.md"
awk '/^## Later/ { print "## F004 — D\nRisk: high\nFence:\n- src/d.txt\nShared:\nBrief:\nChange it.\n" } { print }' "$SCR/b27.md" > "$P/harness/progress/batch.md"
no "check refuses two high-risk tasks" B check
has "check: alone" "alone"; has "check: only low beside it" "$ALONE"
cp "$SCR/b27.md" "$P/harness/progress/batch.md"
F risk F003 medium "fixture" >/dev/null
no "check refuses a high task beside a medium one" B check
has "check, medium: only low beside it" "$ALONE"
F risk F003 low "fixture" >/dev/null
ok "check allows a high task beside low ones" B check
ok "start the low F001" F start F001; ok "start the high F002 beside it" F start F002
F risk F003 high "fixture" >/dev/null
no "start refuses a second high task" F start F003
has "start: runs alone" "runs alone"; has "start: only low beside it" "$ALONE"
F risk F003 medium "fixture" >/dev/null
no "start refuses a medium task beside a high one" F start F003
has "start, medium: runs alone" "runs alone"
F risk F003 low "fixture" >/dev/null
ok "start the low F003 beside the high one" F start F003
for x in F001:a F002:b F003:c; do echo "${x#*:}2" > "$P/.worktrees/${x%:*}/src/${x#*:}.txt"; finish_ok "${x%:*}"; done
F risk F003 medium "fixture" >/dev/null
no "done of the high task refused while a medium one runs" F done F002 "b"
has "done: finished alone" "finished alone"; has "done: only low beside it" "$ALONE"
F risk F003 low "fixture" >/dev/null
ok "done of a low task while the high one runs" F done F001 "a"
F sync F002 >/dev/null 2>&1
ok "done of the high task while a low one runs" F done F002 "b"
F sync F003 >/dev/null 2>&1
ok "done of the last one" F done F003 "c"
eq "main has all three" "$(cat "$P/src/a.txt" "$P/src/b.txt" "$P/src/c.txt" | tr '\n' ' ')" "a2 b2 c2 "

P="$(mkproj "pick app")" || exit 1
cfg "$P" 'PARALLEL=4'
for t in A B C D; do F add "$t" >/dev/null; done
mkscout F001 low "src/a.txt"; mkscout F002 high "src/a.txt"; mkscout F003 high "src/b.txt"; mkscout F004 low "src/c.txt"
B plan >/dev/null
eq "plan picks the first high task that clashes with none" "$(TL batch_tasks | words)" "F001 F003 F004 "
cfg "$P" 'PARALLEL=2'; B plan >/dev/null
eq "no seat free: no high task" "$(TL batch_tasks | words)" "F001 F004 "
cfg "$P" 'PARALLEL=4'; mkscout F004 medium "src/c.txt"; rm -f "$P/harness/progress/batch.md"; B plan >/dev/null
eq "a medium task picked: no high task" "$(TL batch_tasks | words)" "F001 F004 "

rm -f "$P/harness/progress/batch.md"
mkdir -p "$P/src/auth" "$P/src/authors" "$P/db/deep"
echo x > "$P/src/auth/login.ts"; echo x > "$P/src/authors/x.ts"; echo x > "$P/db/deep/001.sql"; echo x > "$P/docs/n.md"; save "risk paths"
# rk <touched path> <expected risk> — run inside a folder with a .sql file: an expanded *.sql would show
rk() { mkscout F009 low "$1"; eq "HIGH_RISK=$HR27: $1" "$(cd "$P/db/deep" && TL 'effective_risk F009')" "$2"; }
HR27='*/auth/* *.sql'; cfg "$P" "HIGH_RISK=\"$HR27\""
rk src/a.txt low; rk src/auth/login.ts high; rk src/authors/x.ts low; rk other/new.sql high
rk src/auth/ high; rk src/auth/new/ high; rk src/ high; rk src/authors/ low; rk docs/ low; rk db/ high
rk Src/AUTH/Login.ts high; rk db/X.SQL high
HR27='src/auth/'; cfg "$P" "HIGH_RISK=\"$HR27\""
rk src/auth/login.ts high; rk src/authors/x.ts low; rk src/ high; rk db/ low
fi

if want 28; then
echo "== 28. Specialist roles and the done gate =="
P="$(mkproj "roles gate app")" || exit 1
for r in db-reviewer test-reviewer sanity-checker; do
  eq "$r is installed" "$(yes_no test -f "$P/harness/roles/$r.md")" "yes"
  eq "$r has one index row" "$(grep -c "\`$r.md\`" "$P/harness/roles/index.md")" "1"
done
eq "front matter" "$(TL 'for r in db-reviewer test-reviewer sanity-checker; do echo "$(role_field $r access):$(role_field $r model):$(role_field $r effort):$(role_field $r required)"; done' | tr '\n' ' ')" "read-only:opus:high: read-only:sonnet:high: read-only:sonnet:high:release "
eq "two have paths" "$(TL 'for r in db-reviewer test-reviewer sanity-checker; do [ -n "$(role_field $r paths)" ] && echo $r; done' | words)" "db-reviewer test-reviewer "
ok "doctor" bash "$P/harness/bin/doctor.sh"
for r in db-reviewer test-reviewer sanity-checker; do hasnt "doctor has nothing on $r" "roles/$r.md"; done
echo x > "$P/seed.sql"; save "a .sql file in the root"   # an unquoted *.sql would expand to it
cd "$P" || exit 1
for t in Plain Data Tests Release Own; do F add "$t" >/dev/null; done
F start F001 >/dev/null; echo a2 > src/a.txt; reviewed F001
eq "changed_files: no harness state" "$(TL 'changed_files F001' | words)" "src/a.txt "
ok "nothing matches: done without a roles record" F done F001 "a"
save "F001"
F start F002 >/dev/null; mkdir -p db/migrations; echo 'create table t (id int);' > db/migrations/001_init.sql; reviewed F002
eq "path_roles names the database reviewer" "$(TL 'path_roles F002' | words)" "db-reviewer "
no "a .sql file: done refused" F done F002 "b"
has "names the role" "db-reviewer"; has "way out: record it" "feature.sh roles F002"; has "way out: none" 'roles F002 none "'
ok "roles shows the match" F roles F002
case "$OUT" in *"Matched by changed paths:"*"db-reviewer"*) pass;; *) fail "roles prints the matched role" "$OUT";; esac
ok "a record that leaves it out" F roles F002 test-reviewer
has "prints a note" "Note"; has "the note names the role" "db-reviewer"
printf 'Verdict: PASS\n' > harness/progress/test-reviewer_F002.md
no "done still refused" F done F002 "b"; has "for the left-out role" "db-reviewer"
F roles F002 db-reviewer >/dev/null
no "recorded but not run" F done F002 "b"; has "no report" "db-reviewer: no report"
printf 'Verdict: FINDINGS (1)\n' > harness/progress/db-reviewer_F002.md
no "FINDINGS refused" F done F002 "b"; has "says FINDINGS" "FINDINGS"
printf 'Verdict: PASS\n' > harness/progress/db-reviewer_F002.md
ok "done with its PASS" F done F002 "b"
save "F002"
F start F003 >/dev/null; mkdir -p tests; echo 'test' > tests/login.test.ts; ( git add tests && git commit -q -m "a committed test" ); reviewed F003
no "a committed test file: done refused" F done F003 "c"; has "names the test reviewer" "test-reviewer"
ok "none with a reason" F roles F003 none "one line of a fixture test"
echo 'select 2;' > db/migrations/002_more.sql
no "none does not cover a role matched later" F done F003 "c"; has "names the later one" "db-reviewer"; hasnt "not the covered one" "test-reviewer"
F roles F003 db-reviewer test-reviewer >/dev/null
ok "none again, replacing a record that names both" F roles F003 none "a fixture test and a fixture migration"
ok "then done" F done F003 "c"
save "F003"
F start F004 >/dev/null; echo a3 > src/a.txt; reviewed F004
F roles F004 sanity-checker >/dev/null
no "a named sanity-checker is required" F done F004 "d"; has "names it" "sanity-checker: no report"
printf 'Verdict: PASS\n' > harness/progress/sanity-checker_F004.md
ok "done with its PASS report" F done F004 "d"
save "F004"
bash harness/bin/role.sh add ui-checker "Checks the screens of a feature and reports problems, never changes code, use when asked" "features that change screens" --no-subagent >/dev/null; save "own role"
F start F005 >/dev/null; echo a4 > src/a.txt; reviewed F005
no "the project's own optional role still needs a record" F done F005 "e"; has "the 1.4.0 refusal" "no roles record"
F roles F005 none "no screens" >/dev/null
ok "done once recorded" F done F005 "e"
cd "$SCR" || exit 1

P="$(mkproj "roles tree app")" || exit 1
cfgc "$P" 'PARALLEL=2'
F add "A" >/dev/null; F add "B" >/dev/null
mkscout F001 low "src/a.txt db/migrations/001.sql"; mkscout F002 low "src/b.txt tests/b.test.js"
B plan >/dev/null; brief_all
ok "check the batch" B check
F start F001 >/dev/null 2>&1; F start F002 >/dev/null 2>&1
mkdir -p "$P/.worktrees/F001/db/migrations" "$P/.worktrees/F002/tests"
echo 'select 1;' > "$P/.worktrees/F001/db/migrations/001.sql"; echo t > "$P/.worktrees/F002/tests/b.test.js"
reviewed F001; reviewed F002
no "worktree: done refused for an untracked .sql file" F done F001 "a"
has "names its reviewer" "db-reviewer"; hasnt "not the other task's" "test-reviewer"
F roles F001 db-reviewer >/dev/null; printf 'Verdict: PASS\n' > "$P/harness/progress/db-reviewer_F001.md"
ok "worktree: done with the PASS" F done F001 "a"
F sync F002 >/dev/null 2>&1
no "worktree: a test file" F done F002 "b"
has "names the test reviewer" "test-reviewer"; hasnt "what the sync brought in is not this task's" "db-reviewer"
F roles F002 none "a fixture test" >/dev/null
ok "worktree: done once recorded" F done F002 "b"
fi

if want 29 30 35; then
NEW="$SCR/main150"; mkdir -p "$NEW/brain"; cp -R "$M/bin" "$M/package" "$NEW/"; printf '# Global lessons\n\n' > "$NEW/brain/lessons.md"   # a copy these sections may change
PROF="$NEW/package/profiles/saas-multitenant"
PHR="$(bash -c '. "$1" && printf %s "$PROFILE_HIGH_RISK"' _ "$PROF/profile.sh" 2>/dev/null)"
I() { bash "$NEW/bin/install.sh" "$P" "$@"; }
hasprof() { # <label> — the profile's files and index rows are there, once
  eq "$1: security-reviewer and the guardrails document" "$(yes_no test -f "$P/harness/roles/security-reviewer.md") $(yes_no test -f "$P/harness/docs/saas-multitenant.md")" "yes yes"
  eq "$1: one row each in the two indexes" "$(grep -c '`security-reviewer.md`' "$P/harness/roles/index.md") $(grep -c '^|.*saas-multitenant.md' "$P/harness/docs/index.md")" "1 1"
  eq "$1: PROFILE is set" "$(TL 'printf %s "$PROFILE"')" "saas-multitenant"
}
fi
if want 29; then
echo "== 29. Upgrade from 1.4.0, then the profile =="
OLD="$SCR/main140"; mkdir -p "$OLD/brain"
cp -R "$FIX/harness-1.4.0/." "$OLD/" || { echo "copying the 1.4.0 fixture failed" >&2; exit 1; }
printf '# Global lessons\n\n' > "$OLD/brain/lessons.md"
P="$(MKM="$OLD" mkproj "old team app")" || exit 1
eq "the fixture starts on 1.4.0" "$(tr -d '\r\n' < "$P/harness/VERSION")" "1.4.0"
cfg "$P" '# our settings' 'SHARED="src/ e2e-lane"' 'PARALLEL=2' 'TESTS_AT_ONCE=2' 'MAX_ATTEMPTS=7' 'DECIDE="advisor"'
printf '\n- Our own extra rule.\n' >> "$P/harness/roles/reviewer.md"
F add "One" >/dev/null; F add "Two" >/dev/null; save "our settings"
ok "a feature in progress" F start F001
C="$P/harness/config.sh"; CK="$(cksum < "$C")"; RK="$(cksum < "$P/harness/roles/reviewer.md")"
S29='echo "$PARALLEL $AGENTS_AT_ONCE $TESTS_AT_ONCE $TEST_WAIT $MAX_ATTEMPTS $DECIDE $ARBITER_MODEL [$ARBITER_EFFORT] [$SHARED] [$HIGH_RISK] [$MODEL_LADDER] [$DOC_PATHS]"'
E29="$(TL "$S29")"; before="$(snap)"
ok "dry run" I --dry-run
has "lists a new role" "roles/db-reviewer.md"; has "says nothing changed" "nothing was changed"
eq "the dry run changed nothing" "$(snap)" "$before"
ok "upgrade" I --yes
eq "on the current version" "$(tr -d '\r\n' < "$P/harness/VERSION")" "$(tr -d '\r\n' < "$M/package/harness/VERSION")"
eq "config.sh is byte for byte the same" "$(cksum < "$C")" "$CK"
eq "the edited role is kept" "$(cksum < "$P/harness/roles/reviewer.md")" "$RK"
eq "the old settings mean the same" "$(TL "$S29")" "$E29"
eq "the older SHARED is split" "$(TL 'printf "%s|%s" "$SHARED_FILES" "$SERIAL_RESOURCES"' | tr -d ' ')" "src/|e2e-lane"
eq "the new roles have index rows" "$(grep -c '`db-reviewer.md`\|`test-reviewer.md`\|`sanity-checker.md`' "$P/harness/roles/index.md")" "3"
eq "the feature is still in progress" "$(F list | grep '^F001' | awk '{print $2}')" "in_progress"
save "harness 1.5.0"   # AGENTS.md may have changed: the installer wants a clean tree
ok "a second run" I --yes
has "nothing to change" "Nothing to change"
ok "doctor after the upgrade" bash "$P/harness/bin/doctor.sh"
ok "the feature still checks" F check F001
echo a2 > "$P/src/a.txt"; reviewed F001
ok "and finishes" F done F001 "one"
save "F001"
I --yes >/dev/null 2>&1; save "documents kept back while F001 ran"
before="$(snap)"
ok "profile dry run" I --profile saas-multitenant --dry-run
has "its plan names the document" "saas-multitenant.md"
eq "the profile dry run changed nothing" "$(snap)" "$before"
ok "a feature in progress before the profile" F start F002
ok "apply the profile" I --profile saas-multitenant --yes
hasprof "upgrade"
eq "the profile has HIGH_RISK patterns" "$(yes_no test -n "$PHR")" "yes"
eq "an empty HIGH_RISK is filled" "$(cd "$P" && TL 'printf %s "$HIGH_RISK"')" "$PHR"
eq "the project's settings are kept" "$(TL 'echo "$PARALLEL $TESTS_AT_ONCE $MAX_ATTEMPTS $DECIDE [$SHARED]"')" "2 2 7 advisor [src/ e2e-lane]"
eq "F002 is still in progress" "$(F list | grep '^F002' | awk '{print $2}')" "in_progress"
ok "doctor with the profile" bash "$P/harness/bin/doctor.sh"
hasnt "the role is filled in and listed" "roles/security-reviewer.md"; hasnt "the document is filled in and listed" "docs/saas-multitenant.md"
save "profile"
ok "the same command again" I --profile saas-multitenant --yes
has "has nothing to change" "Nothing to change"
ok "a run without --profile" I --yes
has "has nothing to change either" "Nothing to change"
hasprof "later run"
printf '\n- A newer rule of the profile.\n' >> "$PROF/harness/roles/security-reviewer.md"
ok "a newer profile, without --profile" I --yes
eq "refreshes the untouched role" "$(yes_no grep -q 'A newer rule of the profile' "$P/harness/roles/security-reviewer.md")" "yes"
printf '\n- Our own security rule.\n' >> "$P/harness/roles/security-reviewer.md"; save "own rule"; RK="$(cksum < "$P/harness/roles/security-reviewer.md")"
printf '\n- Another rule of the profile.\n' >> "$PROF/harness/roles/security-reviewer.md"
ok "a newer profile over a changed role" I --yes
eq "keeps the project's version" "$(cksum < "$P/harness/roles/security-reviewer.md")" "$RK"
echo b2 > "$P/src/b.txt"; reviewed F002
no "the profile's security reviewer is always required" F done F002 "two"; has "names it" "security-reviewer"
printf 'Verdict: PASS\n' > "$P/harness/progress/security-reviewer_F002.md"
ok "done with its PASS" F done F002 "two"
fi

if want 30; then
echo "== 30. The profile: own settings and roles win, unknown names, a fresh install =="
P="$(mkproj "own rules app")" || exit 1
cfg "$P" 'HIGH_RISK="src/pay/"'
bash "$P/harness/bin/role.sh" add security-reviewer "Checks every feature for security problems and reports them, never changes code, use for every feature" "every feature, after the implementer" --always --no-subagent >/dev/null
save "own security reviewer"
RK="$(cksum < "$P/harness/roles/security-reviewer.md")"; before="$(snap)"
no "an unknown profile is refused" I --profile nosuch --yes
has "lists those available" "saas-multitenant"; has "names the unknown one" "nosuch"
eq "and changes nothing" "$(snap)" "$before"
ok "apply the profile" I --profile saas-multitenant --yes
has "prints the profile's patterns as a note" "${PHR:-(profile.sh has no PROFILE_HIGH_RISK)}"
eq "a HIGH_RISK already set is kept" "$(TL 'printf %s "$HIGH_RISK"')" "src/pay/"
eq "an own security-reviewer is kept" "$(cksum < "$P/harness/roles/security-reviewer.md")" "$RK"
hasprof "own rules"
ok "doctor" bash "$P/harness/bin/doctor.sh"
save "profile"
ok "again" I --yes; has "nothing to change" "Nothing to change"
P="$(MKM="$NEW" RAWCFG=1 mkproj "fresh profile app" --profile saas-multitenant)" || exit 1
hasprof "fresh"
eq "fresh: HIGH_RISK is the profile's" "$(cd "$P" && TL 'printf %s "$HIGH_RISK"')" "$PHR"
eq "fresh: the other settings are the template's" "$(TL 'echo "$PARALLEL $AGENTS_AT_ONCE $TESTS_AT_ONCE"')" "5 12 3"
ok "fresh: doctor" bash "$P/harness/bin/doctor.sh"
ok "fresh: again" I --yes; has "fresh: nothing to change" "Nothing to change"
P="$SCR/never"; mkdir -p "$P"; ( cd "$P" && git init -q -b main && echo x > a && git add -A && git commit -q -m init )
no "an unknown profile on a new project" I --profile nosuch --yes
has "lists the profiles there too" "saas-multitenant"
eq "installs nothing" "$(yes_no test -e "$P/harness")" "no"
fi

if want 31; then
echo "== 31. The package: syntax, line endings, nothing left behind =="
bad=""; crs=""; n=0
while IFS= read -r f; do
  n=$((n + 1)); bash -n "$f" 2>/dev/null || bad="$bad ${f#"$M"/}"
  LC_ALL=C grep -qU $'\r' "$f" && crs="$crs ${f#"$M"/}"
done <<EOL
$(find "$M/bin" "$M/package" -type f -name '*.sh')
EOL
eq "there are scripts to check" "$(yes_no test "$n" -gt 20)" "yes"
eq "every script passes bash -n" "$bad" ""
eq "no script has a carriage return" "$crs" ""
eq "git ignores the serial locks" "$(grep -c '^progress/\.serial\.\*' "$M/package/harness/.gitignore")" "1"
fi

# ---- 1.5.0 follow-up: lean reviews and one documentation pass per pull request ----
# File times decide which report counts, so they are set here, never awaited: at <YYYYMMDDhhmm> <file ...>.
at() { touch -t "$1" "${@:2}"; }
T1=200501010000 T2=200601010000 T3=200701010000 T4=200801010000 T5=200901010000 T6=201001010000
# rep <role> <id or batch> <time> <verdict> [covered ids] — a report; a combined one when ids are given.
rep() { local f="$P/harness/progress/$1_$2.md"; { [ -z "${5:-}" ] || printf 'Covers: %s\n' "$5"; printf 'Verdict: %s\n' "$4"; } > "$f"; at "$3" "$f"; }
# built <id> [text] — its implementer's report, at T2; its start moves to T1.
built() { printf 'Built.\n%s\n' "${2:-}" > "$P/harness/progress/impl_$1.md"; at $T2 "$P/harness/progress/impl_$1.md"; at $T1 "$P/harness/progress/start_$1"; }
keep() { cp "$P/harness/config.sh" "$SCR/keep.cfg"; }; back() { cp "$SCR/keep.cfg" "$P/harness/config.sh"; }   # for a setting changed for a moment
exists() { [ -e "$P/harness/progress/$1" ] && echo yes || echo no; }
open_batch() { local i; B plan >/dev/null; brief_all; ok "check the batch" B check; for i in "$@"; do ok "start $i" F start "$i"; done; }
norep() { echo "role $2: no report (harness/progress/$2_$1.md, or the batch's combined harness/progress/$2_B001.md with $1 in its Covers: line)"; }
sec_role() { bash "$P/harness/bin/role.sh" add security-reviewer "Checks features for security problems and reports them, never changes code, use when asked" "features that touch logins" "$@" --no-subagent >/dev/null; }

if want 32; then
echo "== 32. SECURITY_REVIEW_MODE: one combined security and test report, high-risk tasks on their own =="
P="$(mkproj "lean app")" || exit 1
sec_role --always; cfg "$P" 'PARALLEL=4' 'SECURITY_REVIEW_MODE="high_risk_or_pr"'; save "security reviewer"
for t in A B High Styles; do F add "$t" >/dev/null; done
mkscout F001 low "src/a.txt tests/a.test.js"; mkscout F002 low "src/b.txt tests/b.test.js db/migrations/001.sql"
mkscout F003 high "src/c.txt"; mkscout F004 low "docs/g.md src/site.css"
open_batch F001 F002 F003 F004
eq "light_change: nothing changed yet" "$(TL 'light_change F004 && echo yes || echo no')" "no"
ok "batch.sh review" B review
has "the combined line" "Combined review of F001 F002 F004 (low and medium risk), once all of them are built:"
has "the security report's path" "harness/progress/security-reviewer_B001.md"; has "the high one" "On their own: F003 (high risk)"
has "no test file yet" "test-reviewer: skipped (no test changes so far)"; hasnt "per_task: no reviewer line" "feature.sh review F001,"
for x in F001:a F002:b; do W="$P/.worktrees/${x%:*}"; mkdir -p "$W/tests"; echo "${x#*:}2" > "$W/src/${x#*:}.txt"; echo t > "$W/tests/${x#*:}.test.js"; done
mkdir -p "$P/.worktrees/F002/db/migrations" "$P/.worktrees/F004/docs"; echo 'select 1;' > "$P/.worktrees/F002/db/migrations/001.sql"
echo c2 > "$P/.worktrees/F003/src/c.txt"; echo 'a{}' > "$P/.worktrees/F004/src/site.css"; echo g > "$P/.worktrees/F004/docs/g.md"
for i in F001 F002 F003 F004; do built $i; reviewed $i; done
F roles F001 test-reviewer >/dev/null; F roles F002 test-reviewer db-reviewer >/dev/null
ok "batch.sh review, built" B review
has "the test report's path" "harness/progress/test-reviewer_B001.md"; hasnt "there are test changes" "no test changes"
eq "combined_report" "$(TL 'basename "$(combined_report security-reviewer)"')" "security-reviewer_B001.md"
eq "review_risk" "$(TL 'for i in F001 F003; do review_risk $i; done' | words)" "high low "
no "F001 without any report" F done F001 "a"; has "names both reports" "$(norep F001 security-reviewer)"
no "F003 without a report" F done F003 "c"; has "high: only its own report" "role security-reviewer: no report (harness/progress/security-reviewer_F003.md)"
rep security-reviewer B001 $T4 "PASS" "F001 F003"; rep test-reviewer B001 $T4 "PASS" "F001 F002"; rep db-reviewer B001 $T4 "PASS" "F002"
no "F003: the combined report never counts for high risk" F done F003 "c"; has "asks for its own" "security-reviewer_F003.md"
no "F002: db-reviewer stays per task" F done F002 "b"; has "asks for its own" "role db-reviewer: no report (harness/progress/db-reviewer_F002.md)"
rep db-reviewer F002 $T4 "PASS"
no "F002 is not in Covers" F done F002 "b"; has "says so" "$(norep F002 security-reviewer)"
rep security-reviewer B001 $T4 "FINDINGS (1)" "F001 F002"
no "FINDINGS in the combined report" F done F001 "a"; has "says FINDINGS" "role security-reviewer: FINDINGS open"
rep security-reviewer B001 $T3 "PASS" "F001 F002"; at $T4 "$P/harness/progress/impl_F001.md"
no "a combined report older than impl" F done F001 "a"; has "says older" "role security-reviewer: report is older than impl_F001.md"
at $T2 "$P/harness/progress/impl_F001.md"; rep security-reviewer B001 200401010000 "PASS" "F001 F002"
no "a combined report older than the start" F done F001 "a"; has "says so" "role security-reviewer: report is older than the start of F001"
# st32 <id> <role> <text> — what "roles <id>" says of one role
st32() { OUT="$(F roles "$1" 2>&1)"; has "$1 $2" "  $2: $3"; }
rep security-reviewer B001 $T4 "PASS" "F001, F002"
for i in F001 F002; do for r in security-reviewer test-reviewer; do st32 $i $r PASS; done; done
rep security-reviewer F001 $T3 "FINDINGS (1)"; st32 F001 security-reviewer PASS              # the newer of the two counts
rep security-reviewer F001 $T5 "FINDINGS (1)"; st32 F001 security-reviewer "FINDINGS open"
rm -f "$P/harness/progress/security-reviewer_F001.md"
keep
for v in every_task sometimes; do
  cfg "$P" "SECURITY_REVIEW_MODE=\"$v\""
  no "$v: the combined report does not count" F done F001 "a"; has "$v: the old refusal" "role security-reviewer: no report (harness/progress/security-reviewer_F001.md)"
  st32 F004 security-reviewer "no report (harness/progress/security-reviewer_F004.md)"
  back
done
at $T5 "$P/harness/progress/impl_F001.md"   # a fix in F001 only
for r in security-reviewer test-reviewer; do st32 F001 $r "report is older than impl_F001.md"; st32 F002 $r PASS; done
no "F001 is checked again after its fix" F done F001 "a"
rep security-reviewer F001 $T6 "PASS"; rep test-reviewer F001 $T6 "PASS"
ok "F001 with its own newer reports" F done F001 "a"
F sync F002 >/dev/null 2>&1; ok "F002 with the combined ones" F done F002 "b"
ok "roles of the styles task" F roles F004
has "says it is light" "Documents and styles only: no security-reviewer or test-reviewer pass is needed"; hasnt "and asks no report" "security-reviewer: no report"
# lt <path> yes|no — light_change F004 with this file added to it
lt() { local f="$P/.worktrees/F004/$1"; mkdir -p "${f%/*}"; echo x > "$f"; eq "light_change with $1" "$(TL 'light_change F004 && echo yes || echo no')" "$2"; rm -f "$f"; }
lt docs/G2.MD yes; lt a/b.adoc yes; lt src/T.Less yes; lt src/x.js no; lt sub/AGENTS.md no; lt sub/CLAUDE.md no; lt CLAUDE.local.md no; lt .claude/agents/x.md no
ok "batch.sh review, only the styles task is left" B review
has "the pass is skipped" "security-reviewer: skipped (documents and styles only)"
F roles F004 security-reviewer >/dev/null; F sync F004 >/dev/null 2>&1
no "a role the leader named is still asked" F done F004 "d"; has "names it" "security-reviewer: no report"
F roles F004 none "styles and a document" >/dev/null
ok "the styles task needs neither" F done F004 "d"
F sync F003 >/dev/null 2>&1; rep security-reviewer F003 $T6 "PASS"
ok "F003 with its own report" F done F003 "c"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
ok "close" B close
eq "the combined reports are archived" "$(exists security-reviewer_B001.md) $(exists archive/security-reviewer_B001.md) $(exists archive/test-reviewer_B001.md)" "no yes yes"

P="$(mkproj "solo lean app")" || exit 1
cfgc "$P" 'PARALLEL=3' 'SECURITY_REVIEW_MODE="high_risk_or_pr"' 'HIGH_RISK="src/auth/"'
WARN32="HIGH_RISK is set but there is no security-reviewer role"
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "doctor: no security-reviewer" "$WARN32"
sec_role; save "security reviewer"
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; hasnt "doctor: there is one now" "$WARN32"
F add "Login" >/dev/null; F add "Plain" >/dev/null
ok "a solo feature without a scout" F start F001
eq "its risk before it changes anything" "$(TL 'review_risk F001')" "medium"
mkdir -p "$P/src/auth"; echo x > "$P/src/auth/login.ts"; reviewed F001; F roles F001 none "no logins" >/dev/null
eq "its risk once it changed a high-risk file" "$(TL 'review_risk F001')" "high"
no "roles none does not waive the security review" F done F001 "a"; has "names it" "role security-reviewer: no report (harness/progress/security-reviewer_F001.md)"
keep; cfg "$P" 'SECURITY_REVIEW_MODE="every_task"'; OUT="$(F roles F001 2>&1)"; hasnt "every_task: none waives it" "security-reviewer: no report"; back
printf 'Verdict: PASS\n' > "$P/harness/progress/security-reviewer_F001.md"
ok "done with its PASS" F done F001 "a"; save "F001"
F start F002 >/dev/null; echo a2 > "$P/src/a.txt"; reviewed F002; F roles F002 none "no logins" >/dev/null
ok "a plain solo feature needs none" F done F002 "b"
fi

if want 33; then
echo "== 33. REVIEW_GRANULARITY: one review for the low and medium tasks, and close's safety net =="
P="$(mkproj "one review app")" || exit 1
cfgc "$P" 'PARALLEL=3' 'REVIEW_GRANULARITY="risk_based"'
printf 'fail.flag\n' >> "$P/.git/info/exclude"   # lets the tests fail without a file that done or close would refuse
for t in A B High Later More Solo; do F add "$t" >/dev/null; done
mkscout F001 low "src/a.txt"; mkscout F002 low "src/b.txt"; mkscout F003 low "src/c.txt"; mkscout F004 medium "src/a.txt"; mkscout F005 medium "src/a.txt src/b.txt"
open_batch F001 F002 F003
built F001
ok "batch.sh review" B review
has "all three" "Combined review of F001 F002 F003 (low and medium risk), once all of them are built:"
F risk F003 high "found a login check" >/dev/null
ok "batch.sh review, one is high now" B review
has "the combined line" "Combined review of F001 F002 (low and medium risk), once all of them are built:"
has "the command" 'bash harness/bin/feature.sh review F001,F002 APPROVE "'; has "the high one" "On their own: F003 (high risk)"
hasnt "every_task: no security line" "security-reviewer"
built F002; built F003
for x in F001:a F002:b F003:c; do echo "${x#*:}2" > "$P/.worktrees/${x%:*}/src/${x#*:}.txt"; F docs "${x%:*}" none "none" >/dev/null; done
verdicts() { ls "$P/harness/progress" | grep '^review_'; awk -F '\t' '$2 == "approve" || $2 == "reject"' "$P/harness/progress/scores.tsv"; }
# rej <what> <text> <ids> <verdict> — refused, with nothing recorded for any id
rej() { no "$1" F review "$3" "$4" "read the diffs; tests pass"; has "$1" "$2"; eq "$1: nothing recorded" "$(verdicts)" ""; }
rej "a high-risk task in the list" "F003 is high risk: it gets a review of its own" F001,F003 APPROVE
rej "a pending task outside the batch" "F004 is " F001,F004 APPROVE
rej "an unknown id" "F099" F001,F099 APPROVE
rej "a REJECT of two" "a REJECT names one task" F001,F002 REJECT
keep; cfg "$P" 'REVIEW_GRANULARITY="per_task"'
rej "per_task" 'a combined review needs REVIEW_GRANULARITY="risk_based"' F001,F002 APPROVE
OUT="$(B review 2>&1)"; hasnt "per_task: no combined review" "Combined review of"
back
no "done still needs a review" F done F001 "a"; has "says so" "no review recorded"
ok "one APPROVE for both" F review F001,F002 APPROVE "read both diffs; tests pass"
eq "a file for each" "$(cat "$P/harness/progress/review_F001.md" "$P/harness/progress/review_F002.md" | grep -c '^APPROVE')" "2"
eq "a record for each" "$(awk -F '\t' '$2 == "approve" { print $3, $4 }' "$P/harness/progress/scores.tsv" | tr -d '\r')" "F001 combined: F001,F002
F002 combined: F001,F002"
echo red > "$P/.worktrees/F001/fail.flag"
no "done still runs the tests" F done F001 "a"; has "says they fail" "tests fail"
rm -f "$P/.worktrees/F001/fail.flag"
ok "done F001" F done F001 "a"
eq ".batch_done holds the merged commit" "$(tr -d '\r\n' < "$P/harness/progress/.batch_done")" "$(git -C "$P" rev-parse HEAD)"
no "a finished task in the list" F review F002,F001 APPROVE "again"; has "says done" "F001 is done"
F sync F003 >/dev/null 2>&1; F review F003 APPROVE "ok" >/dev/null
ok "the high-risk task with its own review" F done F003 "c"
F sync F002 >/dev/null 2>&1; F risk F002 high "found a token check" >/dev/null
no "risk raised after the combined APPROVE" F done F002 "b"; has "asks for its own review" "F002 was approved in a combined review and is high risk now: it needs a review of its own"
F review F002 APPROVE "on its own" >/dev/null
ok "done with its own" F done F002 "b"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
SC="$P/harness/progress/scores.tsv"; cp "$SC" "$SCR/sc33"; HEAD33="$(git -C "$P" rev-parse HEAD)"
still() { eq "$1: nothing moved" "$(exists batch.md) $(exists .batch) $(exists .batch_done) $(exists documenter_B001.md) $(exists archive/batch_B001.md) $(git -C "$P" rev-parse HEAD)" "yes yes yes yes no $HEAD33"; }
printf '2030-01-01\treject\tF003\tx\n' >> "$SC"
no "close: a done task without an APPROVE" B close; has "names it" "F003 is done without an APPROVE"; still "unapproved"
cp "$SCR/sc33" "$SC"
echo a3 > "$P/src/a.txt"; save "a commit after the last done"; HEAD33="$(git -C "$P" rev-parse HEAD)"
echo red > "$P/fail.flag"
no "close: code after the last done, tests fail" B close; has "says so" "the tests fail on the merged batch"; still "failing tests"
rm -f "$P/fail.flag"
sleep 3600 >/dev/null 2>&1 & holder=$!
mkdir -p "$P/harness/progress/.testslot.1"; echo "$holder" > "$P/harness/progress/.testslot.1/pid"
OUT="$(HX_SLOT_WAIT=0 B close 2>&1)"; RC=$?
kill "$holder" 2>/dev/null; wait "$holder" 2>/dev/null; rm -rf "$P/harness/progress/.testslot.1"
eq "close: no free test slot" "$RC" "75"; still "no slot"
ok "close once they pass" B close
eq "the batch is closed" "$(exists .batch) $(exists archive/batch_B001.md)" "no yes"
mkscout F005 medium "src/b.txt"
open_batch F004 F005
echo a4 > "$P/.worktrees/F004/src/a.txt"; echo b4 > "$P/.worktrees/F005/src/b.txt"; for i in F004 F005; do built $i; F docs $i none "none" >/dev/null; done
ok "the next batch, two medium tasks: one review" F review F004,F005 APPROVE "ok"
sleep 1.1; touch "$P/harness/progress/impl_F004.md"
no "a fix after the combined APPROVE" F done F004 "d"; has "asks the reviewer again" "F004 was changed after its combined approval"
ok "one review again" F review F004,F005 APPROVE "ok"
ok "done F004" F done F004 "d"; F sync F005 >/dev/null 2>&1; ok "done F005" F done F005 "e"
echo n > "$P/docs/n.md"; save "a document after the last done"; echo red > "$P/fail.flag"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B002.md"
ok "only documents after the last done: close runs no tests" B close
rm -f "$P/fail.flag"; ok "a solo feature" F start F006
no "a list with a task in no open batch" F review F006,F005 APPROVE "ok"; has "says so" "F006 is not a task of the open batch"
fi

if want 34; then
echo "== 34. DOC_PASS_MODE: one documentation pass for several batches =="
P="$(mkproj "one docs app")" || exit 1
cfgc "$P" 'PARALLEL=2' 'DOC_PASS_MODE="per_pr"'
DUE="$P/harness/progress/docs_due.tsv"; R34="$P/harness/progress/documenter_B002.md"
for t in A B C D; do F add "$t" >/dev/null; done
mkscout F001 low "src/a.txt"; mkscout F002 low "src/b.txt"; mkscout F003 low "src/c.txt"; mkscout F004 low "src/a.txt"
open_batch F001 F002
BASE1="$(git -C "$P" rev-parse HEAD)"
echo "SOURCE-TEXT a" > "$P/.worktrees/F001/src/a.txt"; echo "SOURCE-TEXT b" > "$P/.worktrees/F002/src/b.txt"
F docs F001 batch architecture >/dev/null; F docs F002 none "none" >/dev/null
built F001 "Docs to update: BULLET-INLINE
- architecture: BULLET-ONE
- architecture: BULLET-TWO

OUT-BLANK"
built F002 "**Docs to update:**
- domain: BULLET-THREE
## Notes
- OUT-HEADING"
for i in F001 F002; do F review $i APPROVE "ok" >/dev/null; done
ok "done F001" F done F001 "a"
no "close refused while F002 runs" B close; has "names it" "F002 is in progress"
ok "docs while F002 runs" B docs; has "names the running task" "F002"; has "says so" "in progress"
F sync F002 >/dev/null 2>&1; ok "done F002" F done F002 "b"
keep; cfg "$P" 'DOC_PASS_MODE="per_batch"'
no "per_batch: close asks for the report" B close; has "names it" "no documenter report: harness/progress/documenter_B001.md"
back
for f in src/c.txt AGENTS.md; do
  echo x >> "$P/$f"; no "close still refuses a change in $f" B close; has "names it" "$f"; git -C "$P" checkout -q -- "$f"
done
eq "nothing is due after the refusals" "$(exists docs_due.tsv)" "no"
ok "close without a documenter" B close
has "says the pass is due once" "The documentation pass is due once, before the pull request: bash harness/bin/batch.sh docs, then: bash harness/bin/batch.sh close --pr"
eq "docs_due.tsv" "$(tr -d '\r' < "$DUE")" "$(printf 'B001\t%s\tF001,F002' "$BASE1")"
eq "the batch is closed, .batch_done stays" "$(exists .batch) $(exists archive/batch_B001.md) $(exists .batch_done)" "no yes yes"
ok "status" B; has "status: due" "Documentation pass due for the pull request: B001 (bash harness/bin/batch.sh docs)"
printf '\nDOC-TEXT\n' >> "$P/harness/docs/design.md"; save "design, between the batches"
open_batch F003 F004
echo "SOURCE-TEXT c" > "$P/.worktrees/F003/src/c.txt"; echo "SOURCE-TEXT d" > "$P/.worktrees/F004/src/a.txt"
F docs F003 batch design >/dev/null; F docs F004 none "none" >/dev/null
built F003 "Docs to update:
- design: BULLET-FOUR
Tests: OUT-KEY"
built F004
for i in F003 F004; do F review $i APPROVE "ok" >/dev/null; done
ok "done F003" F done F003 "c"; F sync F004 >/dev/null 2>&1; ok "done F004" F done F004 "d"
ok "docs: the open batch and the one that is due" B docs
has "the open batch's report" "harness/progress/documenter_B002.md"; has "the due one's documents" "BULLET-ONE"; has "the open one's" "BULLET-FOUR"
ok "close the second batch" B close
eq "two batches are due" "$(cut -f 1 "$DUE" | tr '\n' ' ')" "B001 B002 "
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"
has "doctor" "the documentation pass for B001 B002 is due before the pull request: bash harness/bin/batch.sh docs"
ok "status.sh" bash "$P/harness/bin/status.sh"; has "status.sh: due" "documentation pass due: B001 B002"
ok "status.sh --json" bash "$P/harness/bin/status.sh" --json; OUT="$(printf '%s' "$OUT" | tr -d ' \n')"
has "json: the modes" '"security_review_mode":"every_task","review_granularity":"per_task","doc_pass_mode":"per_pr"'; has "json: due" '"docs_due":["B001","B002"]'
before="$(snap)"
ok "batch.sh docs" B docs
eq "it changes nothing" "$(snap)" "$before"
has "the report to write" "harness/progress/documenter_B002.md"; has "the model" "model=haiku"
has "the diff stat" "src/a.txt"; has "from the first batch's base" "src/b.txt"; has "with its total" "files changed"
has "left to the pass, first batch" "F001: harness/docs/architecture.md"; has "left to the pass, second batch" "F003: harness/docs/design.md"
for b in INLINE ONE TWO THREE FOUR; do has "a bullet" "BULLET-$b"; done
for b in SOURCE-TEXT DOC-TEXT OUT-BLANK OUT-HEADING OUT-KEY; do hasnt "no more than that" "$b"; done
no "close --pr without the report" B close --pr; has "names it" "documenter_B002.md"
printf 'Verdict: PASS\n' > "$R34"; at $T1 "$R34"
no "close --pr with an old report" B close --pr; has "says older" "older"
printf 'Verdict: FINDINGS (1)\n' > "$R34"
no "close --pr with FINDINGS" B close --pr; has "wants a PASS" 'Verdict: PASS'
ok "docs for the second pass" B docs; has "one rung higher" "model=sonnet"
eq "feature.sh model says the same" "$(F model F004 documenter | cut -d ' ' -f 1)" "model=sonnet"
printf 'Verdict: PASS\n' > "$R34"
no "close --pr: deferred documents unchanged" B close --pr
has "the first batch's" "harness/docs/architecture.md was left to this pass by F001"; has "the second's, changed only before its own base" "harness/docs/design.md was left to this pass by F003"
printf '\nMore design.\n' >> "$P/harness/docs/design.md"
no "close --pr: the first batch's is still unchanged" B close --pr
has "names it" "harness/docs/architecture.md was left"; hasnt "not the one that changed" "harness/docs/design.md was left"
eq "still due after the refusals" "$(cut -f 1 "$DUE" | tr '\n' ' ')" "B001 B002 "
printf '\nThe new parts.\n' >> "$P/harness/docs/architecture.md"
ok "close --pr" B close --pr
eq "it committed the documents" "$(git -C "$P" show --name-only --format= HEAD | tr '\n' ' ')" "harness/docs/architecture.md harness/docs/design.md "
eq "nothing is due any more" "$(exists docs_due.tsv) $(exists .batch_done) $(exists documenter_B002.md) $(exists archive/documenter_B002.md)" "no no no yes"
eq "the docs_pass event" "$(awk -F '\t' '$2 == "docs_pass"' "$P/harness/progress/scores.tsv" | wc -l | tr -d ' ')" "1"
no "close --pr again" B close --pr; has "nothing to close" "nothing to close"
ok "docs again" B docs; has "nothing due" "No documentation pass is due."
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; hasnt "doctor: nothing due" "the documentation pass for"
eq "json: nothing due" "$(bash "$P/harness/bin/status.sh" --json | tr -d ' \n' | grep -c '"docs_due":\[\]')" "1"
fi

if want 35; then
echo "== 35. Upgrade with an open batch: the old gates until the three lines are added =="
OLD="$SCR/main150old"; mkdir -p "$OLD/brain"
cp -R "$FIX/harness-1.5.0-early/." "$OLD/" || { echo "copying the early 1.5.0 fixture failed" >&2; exit 1; }
printf '# Global lessons\n\n' > "$OLD/brain/lessons.md"
P="$(MKM="$OLD" RAWCFG=1 mkproj "late app")" || exit 1
sec_role --always
cfg "$P" '# our settings' 'PARALLEL=3' 'TESTS_AT_ONCE=2'; for t in A B C; do F add "$t" >/dev/null; done; save "our settings"
mkscout F001 low "src/a.txt"; mkscout F002 low "src/b.txt"; mkscout F003 low "src/c.txt"
open_batch F001 F002 F003
for x in F001:a F002:b F003:c; do echo "${x#*:}2" > "$P/.worktrees/${x%:*}/src/${x#*:}.txt"; built "${x%:*}"; F docs "${x%:*}" none "none" >/dev/null; done
CK="$(cksum < "$P/harness/config.sh")"; PK="$(cksum < "$P/harness/progress/batch.md")"
ok "upgrade" I --yes
eq "the new scripts are there" "$(yes_no grep -q docs_due "$P/harness/bin/batch.sh")" "yes"
eq "config.sh is byte for byte the same" "$(cksum < "$P/harness/config.sh")" "$CK"
eq "the open batch is kept" "$(cksum < "$P/harness/progress/batch.md") $(TL batch_open_id)" "$PK B001"
eq "it means the old modes" "$(TL 'echo "$SECURITY_REVIEW_MODE $REVIEW_GRANULARITY $DOC_PASS_MODE"')" "every_task per_task per_batch"
save "harness upgrade"
no "no combined review yet" F review F001,F002 APPROVE "ok"; has "says which setting" 'a combined review needs REVIEW_GRANULARITY="risk_based"'
F review F001 APPROVE "ok" >/dev/null; rep security-reviewer B001 $T4 "PASS" "F001 F002 F003"; F sync F001 >/dev/null 2>&1
no "the combined report does not count yet" F done F001 "a"; has "the old refusal" "role security-reviewer: no report (harness/progress/security-reviewer_F001.md)"
rep security-reviewer F001 $T4 "PASS"
ok "done under the old gates" F done F001 "a"
no "close asks for the documenter's report" B close; has "names it" "documenter_B001.md"
cfgc "$P" 'SECURITY_REVIEW_MODE="high_risk_or_pr"' 'REVIEW_GRANULARITY="risk_based"' 'DOC_PASS_MODE="per_pr"'
ok "one review for the other two" F review F002,F003 APPROVE "ok"
for i in F002 F003; do F sync $i >/dev/null 2>&1; ok "done $i with the combined report" F done $i "x"; done
no "close --pr of the open batch" B close --pr; has "asks for the pass" "documenter_B001.md"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
ok "close --pr with it" B close --pr
eq "closed, nothing due" "$(exists .batch) $(exists docs_due.tsv) $(exists .batch_done)" "no no no"
ok "doctor" bash "$P/harness/bin/doctor.sh"
fi

# ---- 1.5.0 follow-up: the final check (REVIEW_GRANULARITY="final_check"), fixes, lessons, measurement ----
FINALCFG=('PARALLEL=3' 'REVIEW_GRANULARITY="final_check"' 'SECURITY_REVIEW_MODE="high_risk_or_pr"' 'DOC_PASS_MODE="per_pr"')
hasi() { local o n; o="$(printf '%s' "$OUT" | tr 'A-Z' 'a-z')"; n="$(printf '%s' "$2" | tr 'A-Z' 'a-z')"; case "$o" in *"$n"*) pass;; *) fail "$1: output lacks '$2' (in any case)" "$OUT";; esac; }
# sc <event> <id> — the details of that event for that id in scores.tsv, one per line
sc() { tr -d '\r' < "$P/harness/progress/scores.tsv" 2>/dev/null | awk -F '\t' -v e="$1" -v i="$2" '$2 == e && $3 == i { print $4 }'; }
branch_there() { yes_no git -C "$P" rev-parse -q --verify "refs/heads/$1"; }
LRN() { bash "$P/harness/bin/learn.sh" "$@"; }
# blk <cause> — the "## <cause>" block of memory/check-proposals.md, in BLK
blk() { BLK="$(awk -v h="## $1" '$0 == h { on = 1; print; next } /^## / { on = 0 } on' "$P/harness/memory/check-proposals.md" 2>/dev/null | tr -d '\r')"; }
inblk() { case "$BLK" in *"$2"*) pass;; *) fail "$1: the block lacks '$2'" "$BLK";; esac; }
# json_ok <what> — OUT parses as JSON (with python or node; said and skipped when neither is installed)
json_ok() {
  local t=""
  if python3 -c 'import json' >/dev/null 2>&1; then t=python3; elif python -c 'import json' >/dev/null 2>&1; then t=python; fi
  if [ -n "$t" ]; then
    printf '%s' "$OUT" | "$t" -c 'import json, sys; json.load(sys.stdin)' >/dev/null 2>&1 && pass || fail "$1: not valid JSON" "$OUT"
  elif node -e '0' >/dev/null 2>&1; then
    printf '%s' "$OUT" | node -e 'JSON.parse(require("fs").readFileSync(0, "utf8"))' >/dev/null 2>&1 && pass || fail "$1: not valid JSON" "$OUT"
  else echo "  (no python or node here: $1 is not parsed as JSON)"; fi
}
# final_setup <name> — final mode, no added role. F001 "Name check" (2 criteria) and F002 "Rounding" (1) are done
#   on the integration branch harness/pr-B001 (batch B001 still open); F003 is pending. tests/b.test.sh names
#   src/b.txt, tests/z.test.sh names nothing. Every test run appends its folder to the file $RUNS.
final_setup() {
  P="$(mkproj "$1")" || return 1
  RUNS="$SCR/runs $1"; INTD="$P/.worktrees/_pr"; FIN="$P/harness/progress/final_check.md"
  mkdir -p "$P/tests"; echo 'grep -q . src/b.txt' > "$P/tests/b.test.sh"; echo 'echo z' > "$P/tests/z.test.sh"
  cfg "$P" "${FINALCFG[@]}" "TEST_COMMAND='pwd >> \"$RUNS\"; bash test.sh'"; save "final mode"
  USER0="$(git -C "$P" rev-parse HEAD)"
  F add "Name check" "rejects an empty name" "trims spaces" >/dev/null; F add "Rounding" "rounds totals up" >/dev/null; F add "Later" "a later change" >/dev/null
  mkscout F001 low "src/a.txt"; mkscout F002 low "src/b.txt"
  open_batch F001 F002
  [ -e "$INTD/.git" ] || { fail "final_setup $1: batch.sh check opens the integration folder .worktrees/_pr"; return 1; }
  echo "a named" > "$P/.worktrees/F001/src/a.txt"; echo "b rounded" > "$P/.worktrees/F002/src/b.txt"
  for i in F001 F002; do F docs $i none "none" >/dev/null; done
  ok "setup: done F001 (no APPROVE in final mode)" F done F001 "names checked"; [ $RC -eq 0 ] || return 1
  F sync F002 >/dev/null 2>&1
  ok "setup: done F002 after its sync" F done F002 "rounding"; [ $RC -eq 0 ] || return 1
}

if want 36; then
echo "== 36. Final check mode: the integration branch, done without a code review, high risk on its own =="
P="$(mkproj "final gate app")" || exit 1
sec_role --always; cfg "$P" "${FINALCFG[@]}"; save "final mode"
F add "Name check" "rejects an empty name" >/dev/null; F add "Rounding" "rounds totals up" >/dev/null; F add "Login" "locks after five tries" >/dev/null
mkscout F001 low "src/a.txt"; mkscout F002 low "src/b.txt"; mkscout F003 high "src/c.txt"
eq "final_mode is on with final_check and PARALLEL=3" "$(TL 'final_mode && echo yes || echo no')" "yes"
eq "review_lean stays for risk_based only" "$(TL 'review_lean && echo yes || echo no')" "no"
eq "no integration branch before the batch check" "$(exists integration.tsv) $(branch_there harness/pr-B001)" "no no"
USER0="$(git -C "$P" rev-parse HEAD)"
open_batch F001 F002 F003
eq "the check writes integration.tsv: branch, base, user's branch" "$(tr -d '\r' < "$P/harness/progress/integration.tsv" | cut -f 1-3)" "$(printf 'harness/pr-B001\t%s\tmain' "$USER0")"
eq "int_branch names it and int_open is true" "$(TL 'int_branch; int_open && echo open')" "harness/pr-B001
open"
eq "the branch starts at the user's HEAD" "$(git -C "$P" rev-parse harness/pr-B001)" "$USER0"
eq ".worktrees/_pr is a worktree on that branch" "$(git -C "$P/.worktrees/_pr" rev-parse --abbrev-ref HEAD)" "harness/pr-B001"
eq "git status of the main folder does not show .worktrees" "$(git -C "$P" status --porcelain | grep -c worktrees)" "0"
case "$(sc batch_check B001)" in "F001 F002 F003 mode=final_check at="[0-9]*) pass;; *) fail "batch_check records mode=final_check and at=<time>" "$(sc batch_check B001)";; esac
eq "start_ref is the integration branch" "$(TL start_ref)" "harness/pr-B001"
eq "the tasks start from it (field 4 of start_<id>)" "$(TL 'for i in F001 F002 F003; do start_branch $i; done' | words)" "harness/pr-B001 harness/pr-B001 harness/pr-B001 "
eq "F001's worktree contains the integration branch" "$(yes_no git -C "$P/.worktrees/F001" merge-base --is-ancestor harness/pr-B001 HEAD)" "yes"
ok "batch.sh review" B review
has "names the high-risk task" "F003"; hasi "says the low and medium tasks get the final check" "final check"
hasnt "prints no combined code review command" "review F001,F002 APPROVE"
no "a combined APPROVE is refused in final mode" F review F001,F002 APPROVE "read both diffs; tests pass"
has "the refusal points to the final check" "batch.sh final"
eq "the refusal records no review" "$(ls "$P/harness/progress" | grep -c '^review_')" "0"
echo a2 > "$P/.worktrees/F001/src/a.txt"; echo b2 > "$P/.worktrees/F002/src/b.txt"; echo c2 > "$P/.worktrees/F003/src/c.txt"
for i in F001 F002 F003; do built $i; F docs $i none "none" >/dev/null; done
no "F001: the combined security report is still required" F done F001 "a"; has "names the report" "$(norep F001 security-reviewer)"
rep security-reviewer B001 $T4 "PASS" "F001 F002"
ok "F001 is done without any APPROVE" F done F001 "a"
eq "F001 is merged on the integration branch" "$(git -C "$P" show harness/pr-B001:src/a.txt)" "a2"
eq "the user's branch and folder did not move" "$(git -C "$P" rev-parse main) $(cat "$P/src/a.txt")" "$USER0 one"
no "F002: the integration branch moved on" F done F002 "b"; has "says to sync" "sync F002"
F sync F002 >/dev/null 2>&1
ok "F002 is done without any APPROVE after its sync" F done F002 "b"
eq "both on the integration branch, none on main" "$(git -C "$P" show harness/pr-B001:src/b.txt) $(git -C "$P" rev-parse main) $(cat "$P/src/b.txt")" "b2 $USER0 two"
F sync F003 >/dev/null 2>&1
no "F003 (high risk) still needs its own APPROVE" F done F003 "c"; has "says no review" "no review recorded"
ok "a REJECT of one task is still allowed" F review F003 REJECT "no lockout after five tries; tests pass"
no "after a REJECT a lesson needs its root cause" LRN "the lockout was missing"; has "asks for --cause" "--cause"
ok "the lesson with its cause" LRN --cause missing-lockout "count failed logins before the lockout"
ok "F003's own APPROVE" F review F003 APPROVE "lockout after five tries; tests pass"
no "F003 still needs its own security report" F done F003 "c"; has "names it" "security-reviewer_F003.md"
rep security-reviewer F003 $T4 "PASS"
ok "F003 is done with its own review and report" F done F003 "c"
eq "F003 is on the integration branch, main has not moved" "$(git -C "$P" show harness/pr-B001:src/c.txt) $(git -C "$P" rev-parse main)" "c2 $USER0"
eq ".batch_done is the integration branch's tested commit" "$(tr -d '\r\n' < "$P/harness/progress/.batch_done")" "$(git -C "$P" rev-parse harness/pr-B001)"
fi

if want 37; then
echo "== 37. The final report: parsing, refusals, the user's acceptance, close --pr =="
if final_setup "report app"; then
R11='| F001.1 | SHIPPED | src/a.txt:1; tests/a.test.sh "rejects empty name" |'
R12='| F001.2 | shipped | test "trims spaces" in tests/a.test.sh |'
R21='| F002.1 | SHIPPED | src/b.txt:1 |'
D21='| F002.1 | DIFFERENT | src/b.txt:1 rounds down, the spec says up |'
M12='| F001.2 | MISSING | no trimming in src/a.txt:1 |'
# fin <verdict> <row ...> — the reviewer's report;  fp — final_problems of the three criteria, in OUT
fin() { local v="$1"; shift; { printf 'Covers: F001 F002\n\n| Criterion | Status | Evidence |\n|---|---|---|\n'; printf '%s\n' "$@"; printf '\nVerdict: %s\n' "$v"; } > "$FIN"; }
fp() { OUT="$(TL 'final_problems F001.1 F001.2 F002.1' 2>&1)"; }
ok "close without --pr" B close
eq "the batch is closed, the integration branch stays open" "$(exists .batch) $(exists integration.tsv) $(yes_no test -e "$INTD/.git")" "no yes yes"
eq "the user's branch holds none of the batch" "$(git -C "$P" rev-parse main) $(cat "$P/src/a.txt") $(cat "$P/src/b.txt")" "$USER0 one two"
eq "the batch is due for the pull request" "$(cut -f 1 "$P/harness/progress/docs_due.tsv" | tr -d '\r')" "B001"
case "$(sc batch_close B001)" in *" at="[0-9]*) pass;; *) fail "batch_close records at=<time>" "$(sc batch_close B001)";; esac
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; hasi "doctor warns that the final check is due" "final check"
ok "status.sh --json" bash "$P/harness/bin/status.sh" --json; OUT="$(printf '%s' "$OUT" | tr -d ' \n')"
has "json: a final_check object" '"final_check":{'; has "json: its branch" '"branch":"harness/pr-B001"'; has "json: open" '"open":true'
before="$(snap)"
ok "batch.sh final" B final
eq "batch.sh final changes nothing" "$(snap)" "$before"
has "names the report to write" "harness/progress/final_check.md"; has "says where to read the code" ".worktrees/_pr"
for c in "F001.1" "rejects an empty name" "F001.2" "trims spaces" "F002.1" "rounds totals up"; do has "lists every criterion done on the branch" "$c"; done
hasnt "not the pending task's criterion" "a later change"
has "names the diff base" "$(tr -d '\r' < "$P/harness/progress/integration.tsv" | cut -f 2 | cut -c 1-7)"
rm -f "$FIN"; fp; eq "final_problems: no report is a problem" "$(yes_no test -n "$OUT")" "yes"
fin PASS "$R11" "$R12" "$R21"; fp; eq "final_problems: a full report with evidence is silent" "$OUT" ""
eq "_final_row: a status in any case reads upper case" "$(TL '_final_row F001.2; echo "$REPLY"')" "SHIPPED"
eq "_final_row: the evidence" "$(TL '_final_row F001.2; case "$FINAL_EVIDENCE" in *"trims spaces"*) echo has;; esac')" "has"
fin PASS "$R11" "$R21"; fp; has "a missing row is a problem" "F001.2"; hasnt "only that row" "F002.1"
fin PASS "$R11" '| F001.2 | SHIPPED | looks fine |' "$R21"; fp; has "a row without path:line or a test name" "F001.2"; hasnt "only that row" "F001.1"
fin PASS "$R11" '| F001.2 | DONE | src/a.txt:2 |' "$R21"; fp; has "an unknown status" "F001.2"
fin "FINDINGS (1)" "$R11" "$M12" "$R21"; fp; has "MISSING, not accepted" "F001.2"
fin "FINDINGS (1)" "$R11" "$R12" "$D21"; fp; has "DIFFERENT, not accepted" "F002.1"
fin PASS "$R11" "$R12" "$D21"; fp; has "a PASS verdict does not hide a DIFFERENT row" "F002.1"
no "accept wants a reason of 10 characters or more" B accept F002.1 "ok"
eq "a refused accept writes nothing" "$(exists accepted.tsv)" "no"
ok "the user accepts the difference" B accept F002.1 "rounding down is what the shop wants for now"
hasi "it says only the user may run it" "user"
eq "accepted.tsv: criterion and reason" "$(tr -d '\r' < "$P/harness/progress/accepted.tsv" | cut -f 1,3)" "$(printf 'F002.1\trounding down is what the shop wants for now')"
eq "decisions.md records it" "$(yes_no grep -q 'F002.1' "$P/harness/memory/decisions.md")" "yes"
eq "accepted: F002.1 yes, F001.2 no" "$(TL 'accepted F002.1 && echo yes || echo no; accepted F001.2 && echo yes || echo no')" "yes
no"
fin "FINDINGS (1)" "$R11" "$R12" "$D21"; fp; eq "an accepted DIFFERENT row and its FINDINGS verdict: silent" "$OUT" ""
at $T1 "$FIN"; fp; eq "a report older than the integration branch's last commit is a problem" "$(yes_no test -n "$OUT")" "yes"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
fin "FINDINGS (1)" "$R11" "$M12" "$D21"; rm -f "$RUNS"
no "close --pr refuses a MISSING row nobody accepted" B close --pr; has "names it" "F001.2"
eq "refused before any test run; nothing moved" "$(yes_no test -e "$RUNS") $(git -C "$P" rev-parse main) $(exists integration.tsv)" "no $USER0 yes"
echo d > "$P/src/d.txt"; save "the user's own commit"; USER1="$(git -C "$P" rev-parse HEAD)"
fin "FINDINGS (1)" "$R11" "$R12" "$D21"
no "close --pr: the user's branch moved on (no fast-forward)" B close --pr; has "says how to bring it in" "batch.sh sync"
eq "the user's branch is unchanged, the integration branch still open" "$(git -C "$P" rev-parse main) $(exists integration.tsv)" "$USER1 yes"
ok "batch.sh sync" B sync
eq "the integration branch has the user's commit" "$(git -C "$P" show harness/pr-B001:src/d.txt)" "d"
printf '\nFINAL-DOC\n' >> "$INTD/harness/docs/design.md"   # the documenter writes in the integration folder
fin "FINDINGS (1)" "$R11" "$R12" "$D21"; rm -f "$RUNS"
ok "close --pr" B close --pr
eq "the tests ran once" "$(wc -l < "$RUNS" 2>/dev/null | tr -d ' ')" "1"
case "$(cat "$RUNS" 2>/dev/null)" in *"/.worktrees/_pr") pass;; *) fail "the tests ran in the integration folder" "$(cat "$RUNS" 2>/dev/null)";; esac
eq "the user's branch now holds the batch, its own commit and the documents" "$(cat "$P/src/a.txt") $(cat "$P/src/b.txt") $(cat "$P/src/d.txt") $(grep -c FINAL-DOC "$P/harness/docs/design.md")" "a named b rounded d 1"
eq "by fast-forward from the user's last commit" "$(yes_no git -C "$P" merge-base --is-ancestor "$USER1" main)" "yes"
eq "the main folder is clean" "$(git -C "$P" status --porcelain -- src harness/docs)" ""
eq "the integration branch and folder are gone" "$(exists integration.tsv) $(yes_no test -e "$INTD") $(branch_there harness/pr-B001)" "no no no"
eq "report and acceptances are archived" "$(exists final_check.md) $(exists accepted.tsv) $(ls "$P/harness/progress/archive" | grep -c -e '^final_check' -e '^accepted')" "no no 2"
eq "the final_check score" "$(sc final_check harness/pr-B001)" "criteria=3 shipped=2 accepted=1 findings=0"
eq "nothing is due any more" "$(exists docs_due.tsv) $(exists .batch_done)" "no no"
fi
fi

if want 38; then
echo "== 38. A finding: fix, fixed, refix shows only that finding, MAX_FIX_ROUNDS =="
if final_setup "fix app"; then
FT="$P/harness/progress/findings.tsv"
fcol() { tr -d '\r' < "$FT" 2>/dev/null | awk -F '\t' -v n="$1" -v c="$2" '$1 == n { print $c }'; }   # <finding n> <column>
INT0="$(git -C "$P" rev-parse harness/pr-B001)"
ok "a finding on F002.1" B fix F002.1 "rounds down, the spec says up"
has "prints the next command" "fixed 1"
eq "findings.tsv: n, criterion, open, text" "$(fcol 1 1)|$(fcol 1 2)|$(fcol 1 5)|$(fcol 1 6)" "1|F002.1|open|rounds down, the spec says up"
s="$(fcol 1 4)"; case "$INT0" in "$s"?*|"$s") [ ${#s} -ge 7 ] && pass || fail "findings.tsv: the base is the integration HEAD" "$s / $INT0";; *) fail "findings.tsv: the base is the integration HEAD" "$s / $INT0";; esac
eq "the finding score" "$(sc finding F002)" "F002.1 #1"
eq "a lesson is due for the finding" "$(tr -d '\r' < "$P/harness/progress/.lesson_due")" "F002 finding #1 F002.1"
no "learn.sh without the root cause is refused" LRN "rounding went the wrong way"; has "asks for --cause" "--cause"
ok "learn.sh with the cause" LRN --cause rounding-rule --paths "src/b.txt" "round totals up, never down"
eq "the lesson is no longer due" "$(exists .lesson_due)" "no"
no "fixed refuses when nothing changed" B fixed 1
eq "the finding stays open" "$(fcol 1 5)" "open"
echo "b rounded up" > "$INTD/src/b.txt"; echo 'echo round' > "$INTD/tests/round.test.sh"
ok "fixed 1" B fixed 1
has "prints the refix command" "refix 1"
FIX1="$(git -C "$INTD" rev-parse HEAD)"
eq "one commit in the integration folder, nothing left over" "$(git -C "$INTD" log -1 --format=%s)|$(git -C "$INTD" status --porcelain | wc -l | tr -d ' ')" "fix F002.1: finding 1|0"
s="$(fcol 1 5)"; case "$s" in "fixed "?*) case "$FIX1" in "${s#fixed }"*) pass;; *) fail "the finding is marked fixed with the fix commit" "$s / $FIX1";; esac;; *) fail "the finding is marked 'fixed <sha>'" "$s";; esac
eq "the fix is on the integration branch, not on main" "$(git -C "$P" rev-parse harness/pr-B001) $(git -C "$P" rev-parse main)" "$FIX1 $USER0"
ok "a finding on F001.2" B fix F001.2 "does not trim tabs"
LRN --cause tab-trim "trim tabs as well as spaces" >/dev/null 2>&1
before="$(snap)"; rm -f "$RUNS"
ok "refix 1" B refix 1
eq "refix changes nothing and runs no tests" "$(snap) $(yes_no test -e "$RUNS")" "$before no"
has "the finding" "rounds down, the spec says up"; hasnt "not the other finding" "does not trim tabs"
has "the fix diff: its file" "src/b.txt"; has "the fix diff: its patch" "+b rounded up"
has "a test file the fix changed" "tests/round.test.sh"; has "a test file that names the changed file" "tests/b.test.sh"
hasnt "not a test file that names neither" "tests/z.test.sh"; hasnt "not a file the fix did not touch" "src/a.txt"
eq "MAX_FIX_ROUNDS defaults to 2" "$(TL 'echo $MAX_FIX_ROUNDS')" "2"
ok "a second round on F002.1" B fix F002.1 "negative totals still round down"
LRN --cause rounding-rule "negative totals round up too" >/dev/null 2>&1
no "a third round on F002.1 is past MAX_FIX_ROUNDS" B fix F002.1 "and once more"
eq "the refusal records no finding" "$(wc -l < "$FT" | tr -d ' ')" "3"
eq "F002 waits on the user (its question file)" "$(exists question_F002.md)" "yes"
ok "the user answers" F answer F002 "round half up; I checked the examples"
eq "the user's branch never moved" "$(git -C "$P" rev-parse main)" "$USER0"
fi
fi

if want 39; then
echo "== 39. Lessons: the root cause, a repeat proposes a check, the user's approval runs it =="
P="$(mkproj "lessons app")" || exit 1
LS="$P/harness/memory/lessons.md"; CPF="$P/harness/memory/check-proposals.md"; CKF="$P/harness/checks.tsv"
F add "Totals" "totals round up" >/dev/null; F add "rounding of taxes" "taxes round up" >/dev/null; F add "Colour picker" >/dev/null
F start F001 >/dev/null; echo "rounds down" > "$P/src/a.txt"
ok "a REJECT" F review F001 REJECT "totals round down"
C39="$P/harness/config.sh"; cp "$C39" "$C39.keep"; printf '%s\n' PARALLEL=3 'REVIEW_GRANULARITY="final_check"' >> "$C39"
no "with the final check on, after a REJECT, learn.sh without --cause is refused" LRN "totals rounded down"; has "asks for the root cause" "--cause"
eq "the lesson is still due" "$(exists .lesson_due)" "yes"; mv "$C39.keep" "$C39"
no "a cause of two letters is refused" LRN --cause ab "totals rounded down"
ok "a lesson with its cause and paths" LRN --cause rounding-rule --paths "src/a.txt" "totals round up, never down"
eq "the cause is the tag column; the paths end the text" "$(tr -d '\r' < "$LS" | grep 'totals round up, never down' | awk -F ' [|] ' '{ print $4 "|" $5 }')" "rounding-rule|totals round up, never down [paths: src/a.txt]"
eq "the due lesson is cleared" "$(exists .lesson_due)" "no"
eq "one lesson of a cause proposes nothing" "$(yes_no grep -q '^## rounding-rule' "$CPF")" "no"
ok "a second lesson of the same cause" LRN --cause rounding-rule "taxes round up as well"
has "tells how to propose a check to the user" "learn.sh check propose"
blk rounding-rule; inblk "a proposal block" "## rounding-rule"; inblk "it is proposed" "Status: proposed"
for i in $(tr -d '\r' < "$LS" | grep ' | rounding-rule | ' | awk '{ print $2 }'); do inblk "it names the lesson" "$i"; done
LRN "plain lesson one" >/dev/null 2>&1; LRN "plain lesson two" >/dev/null 2>&1
eq "general lessons never propose a check" "$(grep -c '^## general' "$CPF")" "0"
ok "a third lesson of the same cause" LRN --cause rounding-rule "round each line, not only the total"
eq "still one block for the cause" "$(grep -c '^## rounding-rule' "$CPF")" "1"
ok "--tag works as before" LRN --tag testing "a tagged lesson"
eq "its tag column" "$(tr -d '\r' < "$LS" | grep 'a tagged lesson' | awk -F ' [|] ' '{ print $4 }')" "testing"
no "a check command on two lines is refused" LRN check propose rounding-rule "$(printf 'true\ntrue')" "two lines"
ok "the AI drafts the check" LRN check propose rounding-rule '! grep -q down src/a.txt' "totals must never round down"
ok "check list" LRN check list; has "lists the cause" "rounding-rule"
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "doctor lists the pending proposal" "rounding-rule"
eq "nothing is approved before the user approves" "$(yes_no test -e "$CKF")" "no"
eq "run_checks without checks.tsv passes" "$(TL "run_checks '$P' && echo pass")" "pass"
ok "the user approves it" LRN check approve rounding-rule
eq "checks.tsv: cause and command" "$(tr -d '\r' < "$CKF" | cut -f 1,2)" "$(printf 'rounding-rule\t! grep -q down src/a.txt')"
blk rounding-rule; inblk "the block says approved" "Status: approved"
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "doctor lists the approved check" "rounding-rule"
LRN --cause rounding-rule "round credits up as well" >/dev/null 2>&1
eq "an approved cause is not proposed again" "$(grep -c '^## rounding-rule' "$CPF")" "1"
OUT="$(TL "run_checks '$P'" 2>&1)"; RC=$?
eq "run_checks fails on 'rounds down'" "$RC" "1"; has "and names the check" "check rounding-rule failed (exit 1)"
F review F001 APPROVE "ok for the test" >/dev/null; F docs F001 none "none" >/dev/null
no "done: a failing approved check refuses like failing tests" F done F001 "totals"; has "names the check" "check rounding-rule failed"
eq "the refusal counts as an attempt" "$(nsc attempt F001)" "1"
echo "rounds up" > "$P/src/a.txt"
ok "done once the check passes" F done F001 "totals"
ok "start a feature whose title names the cause" F start F002
has "prints the lessons first" "Lessons to read first:"; has "a lesson of that cause" "(rounding-rule)"; hasnt "never a general one" "(general)"
eq "lessons_for: the lessons of the cause, at most 5" "$(TL 'lessons_for F002' | grep -c '^- L')" "4"
eq "lessons_for: nothing for a feature no lesson concerns" "$(TL 'lessons_for F003')" ""
LRN --cause tab-trim "trim tabs" >/dev/null 2>&1; LRN --cause tab-trim "trim tabs in names too" >/dev/null 2>&1
eq "a second cause gets its proposal" "$(grep -c '^## tab-trim' "$CPF")" "1"
ok "check reject" LRN check reject tab-trim "a review catches it"
blk tab-trim; case "$BLK" in *[Rr]ejected*) pass;; *) fail "the block says rejected" "$BLK";; esac
LRN --cause tab-trim "trim tabs in addresses" >/dev/null 2>&1
eq "a rejected cause is not proposed again and never runs" "$(grep -c '^## tab-trim' "$CPF") $(grep -c '^tab-trim' "$CKF")" "1 0"
fi

if want 40; then
echo "== 40. Measurement: tokens, escaped defects, score.sh --batches by mode =="
P="$(mkproj "measure app")" || exit 1
F add "Totals" "totals round up" >/dev/null; F add "Taxes" >/dev/null
F start F001 >/dev/null; echo a2 > "$P/src/a.txt"; finish_ok F001
ok "done F001" F done F001 "totals"
ok "usage: the tokens the tool showed" F usage F001 --tokens 1200 --note "the AI tool"
case "$(sc usage F001)" in "tokens=1200"*) pass;; *) fail "usage is scored as tokens=1200" "$(sc usage F001)";; esac
no "tokens are digits only" F usage F001 --tokens 12k
no "usage without --tokens" F usage F001
eq "only the good one is recorded" "$(sc usage F001 | wc -l | tr -d ' ')" "1"
no "--fixes an unknown feature" F add "Fix" --fixes F009
no "--fixes a feature that is not done" F add "Fix taxes" --fixes F002
eq "a refused add adds nothing" "$(F list | grep -c '^F')" "2"
ok "a defect that escaped F001" F add "Fix negative totals" "negatives round up" --fixes F001
has "adds F003" "Added F003"
eq "the escaped record names the new feature" "$(sc escaped F001)" "F003"
ok "--fixes with --after" F add "Fix credits" --fixes F001 --after F003
eq "both are recorded" "$(sc escaped F001 | words)" "F003 F004 "
eq "--after is kept" "$(F list | grep '^F004' | grep -c '(after F003)')" "1"
SCX="$P/harness/progress/scores.tsv"
{ # B001: a batch from before 1.5 (no mode=, no at=); B002: final_check, 90 minutes; B003: still open
  printf '2026-01-05\tbatch_check\tB001\tF001 F002\n'
  printf '2026-01-05\tapprove\tF001\tok\n'; printf '2026-01-05\treject\tF002\trounds down\n'; printf '2026-01-05\tapprove\tF002\tok\n'
  printf '2026-01-06\tbatch_close\tB001\tdone: F001 F002\n'
  printf '2026-02-01\tbatch_check\tB002\tF003 F004 mode=final_check at=2026-02-01T10:00:00Z\n'
  printf '2026-02-01\tusage\tF003\ttokens=1000\n'; printf '2026-02-01\tusage\tF004\ttokens=3000\n'
  printf '2026-02-01\tfinding\tF003\tF003.1 #1\n'
  printf '2026-02-01\tbatch_close\tB002\tdone: F003 F004 at=2026-02-01T11:30:00Z\n'
  printf '2026-02-03\tescaped\tF001\tF005\n'
  printf '2026-02-04\tbatch_check\tB003\tF006 mode=final_check at=2026-02-04T09:00:00Z\n'
} > "$SCX"
ok "score.sh --batches" bash "$P/harness/bin/score.sh" --batches
has "lists B001" "B001"; has "lists B002" "B002"; hasnt "an open batch is not listed" "B003"
has "a batch without mode= is the old setting" "per_task (before 1.5)"; has "the final_check batch" "final_check"
has "minutes from at= to at=" "90"; has "no times: a question mark" "?"
has "B002's tokens" "4000"; has "B001 has none" "not reported"; has "tokens per task in the final_check mode" "2000"
ok "score.sh without --batches still works" bash "$P/harness/bin/score.sh"
ok "score.sh --batches --json" bash "$P/harness/bin/score.sh" --batches --json
json_ok "score.sh --batches --json"
J="$(printf '%s' "$OUT" | tr -d ' \n')"
for x in '"B001"' '"B002"' 'per_task(before1.5)' '"final_check"' 4000; do case "$J" in *"$x"*) pass;; *) fail "json has $x" "$OUT";; esac; done
case "$J" in *'"B003"'*) fail "json: an open batch is not listed" "$OUT";; *) pass;; esac
fi

if want 41; then
echo "== 41. The older modes are unchanged; a new install gets the final check =="
P="$(mkproj "older modes app")" || exit 1
cfgc "$P" 'PARALLEL=3'
for t in A B C; do F add "$t" "it works" >/dev/null; done
mkscout F001 low "src/a.txt"; mkscout F002 low "src/b.txt"; mkscout F003 low "src/c.txt"
eq "per_task: final mode is off; MAX_FIX_ROUNDS is 2 there too" "$(TL 'final_mode && echo yes || echo no; echo $MAX_FIX_ROUNDS')" "no
2"
open_batch F001 F002 F003
eq "per_task: no integration branch" "$(exists integration.tsv) $(yes_no test -e "$P/.worktrees/_pr") $(branch_there harness/pr-B001) $(TL start_ref)" "no no no main"
case "$(sc batch_check B001)" in "F001 F002 F003 mode=per_task at="[0-9]*) pass;; *) fail "per_task: batch_check gains mode= and at= as well" "$(sc batch_check B001)";; esac
eq "per_task: the tasks start from main" "$(TL 'start_branch F001')" "main"
for x in F001:a F002:b F003:c; do echo "${x#*:}2" > "$P/.worktrees/${x%:*}/src/${x#*:}.txt"; F docs "${x%:*}" none "none" >/dev/null; done
no "per_task: done needs an APPROVE" F done F001 "a"; has "says so" "no review recorded"
ok "per_task: a REJECT" F review F001 REJECT "not yet"; ok "per_task: the lesson after a REJECT needs no --cause, as before" LRN "read the spec twice"
F review F001 APPROVE "ok" >/dev/null
ok "per_task: done" F done F001 "a"; has "merges into main" "Merged into main"
eq "main has F001" "$(cat "$P/src/a.txt")" "a2"
OUT="$(bash "$P/harness/bin/status.sh" --json 2>&1 | tr -d ' \n')"; has "json: final_check is null" '"final_check":null'
keep; cfg "$P" 'REVIEW_GRANULARITY="risk_based"'
ok "risk_based: one review for two tasks" F review F002,F003 APPROVE "read both diffs; tests pass"
for i in F002 F003; do F sync $i >/dev/null 2>&1; ok "risk_based: done $i" F done $i "x"; has "merges into main" "Merged into main"; done
back
eq "main has all three; still no integration branch" "$(cat "$P/src/b.txt") $(cat "$P/src/c.txt") $(exists integration.tsv)" "b2 c2 no"
keep; cfg "$P" 'PARALLEL=1' 'REVIEW_GRANULARITY="final_check"'
eq "final_check without team mode is off" "$(TL 'final_mode && echo yes || echo no')" "no"
back
P="$(RAWCFG=1 mkproj "template app")" || exit 1
C="$P/harness/config.sh"
eq "the template sets final_check" "$(grep -c '^REVIEW_GRANULARITY="final_check"' "$C")" "1"
eq "a fresh install: final mode on, two fix rounds" "$(TL 'final_mode && echo yes || echo no; echo "$REVIEW_GRANULARITY $MAX_FIX_ROUNDS"')" "yes
final_check 2"
ok "doctor on a fresh install" bash "$P/harness/bin/doctor.sh"
cp "$C" "$SCR/c41"; grep -v -e '^REVIEW_GRANULARITY=' -e '^MAX_FIX_ROUNDS=' "$SCR/c41" > "$C"
eq "a config.sh without the line keeps per_task (and 2 rounds)" "$(TL 'echo "$REVIEW_GRANULARITY $MAX_FIX_ROUNDS"')" "per_task 2"
rm -f "$C"
eq "no config.sh: final_check" "$(TL 'echo "$REVIEW_GRANULARITY"')" "final_check"
cp "$SCR/c41" "$C"
fi

if want 42; then
echo "== 42. A throwaway project in a temporary folder never reaches the real brain =="
# HX_TEMP_DIRS makes $SCR/tmpzone the only temporary folder, so the copied main harness ($M) counts
# as a real one and a project under tmpzone as a throwaway fixture.
TZ42="$SCR/tmpzone"; P="$TZ42/fixture proj"; mkdir -p "$P/src"; echo a > "$P/src/a.txt"; echo 'echo ok' > "$P/test.sh"
( cd "$P" && git init -q -b main && git config core.autocrlf false && git add -A && git commit -q -m init ) || exit 1
brain42() { cat "$M/brain/registry.tsv" "$M/brain/INDEX.md" "$M/brain/events.log" 2>/dev/null | cksum; ls "$M/brain/archive" 2>/dev/null; }
B0="$(brain42)"
export HX_TEMP_DIRS="$TZ42"
ok "dry run in a temporary folder" bash "$M/bin/install.sh" "$P" --test-cmd "bash test.sh" --dry-run
has "the plan says it will not be registered" "Not registered in this main harness"; has "and how to register it anyway" "HX_REGISTER_TEMP=1"
ok "install in a temporary folder" bash "$M/bin/install.sh" "$P" --test-cmd "bash test.sh" --yes
eq "it is installed" "$(yes_no test -f "$P/harness/VERSION")" "yes"
eq "registry, index, events log and archive of the main harness are unchanged" "$(brain42)" "$B0"
eq "the project is not in the registry" "$(cat "$M/brain/registry.tsv" 2>/dev/null | grep -c 'fixture proj')" "0"
( cd "$P" && git add -A && git commit -q -m install ) || exit 1
ok "a second run" bash "$M/bin/install.sh" "$P" --yes; has "nothing to change" "Nothing to change"
eq "the second run changed nothing in the brain either" "$(brain42)" "$B0"
bash "$P/harness/bin/learn.sh" "fixture lesson that must not reach the archive" >/dev/null 2>&1
ok "uninstall dry run" bash "$M/bin/uninstall.sh" "$P" --dry-run; has "the plan keeps the brain" "keep    the main brain as it is"
ok "uninstall" bash "$M/bin/uninstall.sh" "$P" --yes
eq "the harness is gone from the project" "$(yes_no test -e "$P/harness")" "no"
eq "the brain is still unchanged: no archived lessons, no registry or index change" "$(brain42)" "$B0"
( cd "$P" && git add -A && git commit -q -m uninstall ) || exit 1
ok "HX_REGISTER_TEMP=1 registers it" env HX_REGISTER_TEMP=1 bash "$M/bin/install.sh" "$P" --yes
eq "now it is in the registry" "$(cat "$M/brain/registry.tsv" 2>/dev/null | grep -c 'fixture proj')" "1"
( cd "$P" && git add -A && git commit -q -m install2 ) || exit 1
ok "uninstall of a registered one" bash "$M/bin/uninstall.sh" "$P" --yes
eq "uninstall removes it from the registry as usual" "$(cat "$M/brain/registry.tsv" 2>/dev/null | grep -c 'fixture proj')" "0"
unset HX_TEMP_DIRS
P2="$SCR/registered proj"; mkdir -p "$P2"; echo 'echo ok' > "$P2/test.sh"
( cd "$P2" && git init -q -b main && git config core.autocrlf false && git add -A && git commit -q -m init ) || exit 1
ok "install outside a temporary folder (default list)" env HX_TEMP_DIRS="$TZ42" bash "$M/bin/install.sh" "$P2" --test-cmd "bash test.sh" --yes
eq "a project outside the temporary folders is registered as before" "$(cat "$M/brain/registry.tsv" 2>/dev/null | grep -c 'registered proj')" "1"
T42='src="$1"; . "$src"; for d in /tmp/x /var/tmp/x "/c/Users/A/AppData/Local/Temp/x y" "C:/Users/A/AppData/Local/Temp/x" /private/var/folders/x /c/Apps/x "/home/u/my tmp/x"; do in_temp "$d" && printf "y" || printf "n"; done'
eq "the default list: /tmp, /var/tmp, Windows Temp (both spellings) and macOS folders count; others do not" \
  "$(env -u HX_TEMP_DIRS -u TMPDIR -u TEMP -u TMP bash -c "$T42" _ "$M/bin/lib.sh")" "yyyyynn"
eq "a drive written two ways (C:/x and /c/x) is the same folder" "$(HX_TEMP_DIRS='/c/Work/tmp' bash -c 'src="$1"; . "$src"; in_temp "C:/Work/Tmp/p" && in_temp "/c/work/tmp/q" && ! in_temp "C:/Work/other" && echo same' _ "$M/bin/lib.sh")" "same"
eq "a main harness in a temporary folder (the test suite's own copy) still registers its projects" \
  "$(env -u HX_TEMP_DIRS -u TMPDIR -u TEMP -u TMP bash -c 'src="$1"; . "$src"; in_temp /tmp/suite/main && in_temp /tmp/suite/p && echo both' _ "$M/bin/lib.sh")" "both"
fi

# ---- 1.6.0: no duplicate work at close --pr ----
# high_setup <name> <F001 risk> <F002 risk> — final mode with the security-reviewer; F001 and F002 started in batch
#   B001 on the integration branch. Every test run appends its folder to $RUNS.
high_setup() {
  P="$(mkproj "$1")" || return 1
  RUNS="$SCR/runs $1"; INTD="$P/.worktrees/_pr"
  sec_role --always; cfg "$P" "${FINALCFG[@]}" "TEST_COMMAND='pwd >> \"$RUNS\"; bash test.sh'"; save "final mode"
  USER0="$(git -C "$P" rev-parse HEAD)"
  F add "Login" "locks after five tries" >/dev/null; F add "Name check" "rejects an empty name" >/dev/null
  mkscout F001 "$2" "src/a.txt"; [ -z "${3:-}" ] || mkscout F002 "$3" "src/b.txt"
  if [ -n "${3:-}" ]; then open_batch F001 F002; else open_batch F001; fi
  [ -e "$INTD/.git" ] || { fail "high_setup $1: the integration folder"; return 1; }
}
# own_done <id> <file> — build, review on its own, security report, done (as section 36 did for F003)
own_done() {
  echo "$1 built" > "$P/.worktrees/$1/src/$2"; built "$1"; F docs "$1" none "none" >/dev/null
  F review "$1" APPROVE "own review; tests pass" >/dev/null; rep security-reviewer "$1" $T4 "PASS"
  ok "done $1 with its own review" F done "$1" "x"
}
own() { yes_no TL "int_own_only $*"; }
# later <id> — its work goes to a branch of its own (since 1.8.0 close --pr waits for a parked feature)
later() { F rollback "$1" "after the pull request" >/dev/null 2>&1; LRN "fixture: $1 comes later, $P" >/dev/null 2>&1; }

if want 43; then
echo "== 43. 1.6.0: all tasks high risk: no combined final check; the tested commit is not tested again =="
if high_setup "own app" high low && F park F002 "after the pull request" >/dev/null; then
own_done F001 a.txt
eq "done records F001 as reviewed on its own, with the HEAD before and after" "$(tr -d '\r' < "$P/harness/progress/int_own")" "F001$(printf '\t')$(cut -f 2 "$P/harness/progress/integration.tsv")$(printf '\t')$(git -C "$INTD" rev-parse HEAD)"
eq "a commit by hand breaks the chain, even with a later tested HEAD" "$(cp "$P/harness/progress/int_tested" "$SCR/it.bak"; echo x > "$INTD/src/h.txt"; git -C "$INTD" add -A >/dev/null 2>&1; git -C "$INTD" commit -qm hand >/dev/null 2>&1; printf '%s\t%s\n' "$(git -C "$INTD" rev-parse HEAD)" "$(cut -f 2 "$SCR/it.bak")" > "$P/harness/progress/int_tested"; own F001; git -C "$INTD" reset -q --hard HEAD~1; cp "$SCR/it.bak" "$P/harness/progress/int_tested")" "no"
eq "done records the tested commit and a test sum" "$(cut -f 1 "$P/harness/progress/int_tested" | tr -d '\r')" "$(git -C "$INTD" rev-parse HEAD)"
eq "int_tested_at the integration HEAD" "$(yes_no TL "int_tested_at $(git -C "$INTD" rev-parse HEAD)")" "yes"
eq "a changed TEST_COMMAND is not taken as tested" "$(yes_no TL "TEST_COMMAND='bash other.sh'; int_tested_at $(git -C "$INTD" rev-parse HEAD)")" "no"
eq "KNOWN_RED=yes is never taken as tested" "$(yes_no TL "KNOWN_RED=yes; int_tested_at $(git -C "$INTD" rev-parse HEAD)")" "no"
eq "int_own_only F001" "$(own F001)" "yes"
eq "an unrecorded task is not covered" "$(own F001 F002)" "no"
printf '1\tF001.1\t2026-01-01\tabc\topen\tx\n' > "$P/harness/progress/findings.tsv"
eq "a finding ever recorded needs the report" "$(own F001)" "no"; rm -f "$P/harness/progress/findings.tsv"
ok "close the batch" B close
before="$(snap)"
ok "batch.sh final" B final; has "says no combined final check is needed" "No combined final check is needed"
hasnt "lists no criteria to review" "Report: harness/progress/final_check.md"
eq "final changes nothing" "$(snap)" "$before"
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "doctor says close --pr is due, without the report" "no combined final check needed"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
printf 'gate-x\tfalse\n' > "$P/harness/checks.tsv"; rm -f "$RUNS"; later F002
no "a failing approved check still refuses when the tests are skipped" B close --pr; has "names the check" "approved check fails"
eq "no test ran; nothing moved" "$(yes_no test -e "$RUNS") $(git -C "$P" rev-parse main)" "no $USER0"
rm -f "$P/harness/checks.tsv"
echo d > "$P/src/d.txt"; save "the user's own commit"; USER1="$(git -C "$P" rev-parse HEAD)"
ok "batch.sh sync (no conflicts)" B sync
eq "after a sync the own reviews no longer cover the branch" "$(own F001)" "no"
eq "and the new HEAD is not the tested one" "$(yes_no TL "int_tested_at $(git -C "$INTD" rev-parse HEAD)")" "no"
ok "batch.sh final after the sync" B final; hasnt "asks for the combined check again" "No combined final check"; has "lists F001's criterion" "F001.1"
rm -f "$RUNS"
no "close --pr after the sync wants the report" B close --pr; has "names the report" "no final check report"
eq "nothing moved" "$(yes_no test -e "$RUNS") $(git -C "$P" rev-parse main) $(exists integration.tsv)" "no $USER1 yes"
fi
if high_setup "own fast app" high low && later F002; then
own_done F001 a.txt
B close >/dev/null 2>&1; printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"; rm -f "$RUNS"
ok "close --pr right after done" B close --pr
has "says why the tests did not run again" "No second test run"
has "says no combined final check was needed" "No combined final check was needed"
eq "no second TEST_COMMAND run" "$(yes_no test -e "$RUNS")" "no"
eq "the user's branch got F001" "$(cat "$P/src/a.txt")" "F001 built"
eq "the records are gone with the integration branch" "$(exists int_own) $(exists int_tested) $(exists integration.tsv)" "no no no"
eq "scored as final_own, not as a review" "$(sc final_own harness/pr-B001) | $(sc final_check harness/pr-B001)" "tasks=1 criteria=1 | "
fi
# Security fix of 095e3aa: a high-risk task done without a security-reviewer PASS of its own is not
# recorded in int_own, even though the role file exists (1.6.0 first draft: the file alone was enough).
P="$(mkproj "no own sec app")" || exit 1
RUNS="$SCR/runs no own sec app"; INTD="$P/.worktrees/_pr"
sec_role; cfg "$P" "${FINALCFG[@]}" 'SECURITY_REVIEW_MODE="every_task"' "TEST_COMMAND='pwd >> \"$RUNS\"; bash test.sh'"; save "final mode, security per task by record"
F add "Login" "locks after five tries" >/dev/null; F add "Name check" "rejects an empty name" >/dev/null
mkscout F001 high "src/a.txt"; mkscout F002 low "src/b.txt"; open_batch F001 F002; F park F002 "after the pull request" >/dev/null
echo "F001 built" > "$P/.worktrees/F001/src/a.txt"; built F001; F docs F001 none "none" >/dev/null
F roles F001 none "no login code in this change" >/dev/null
F review F001 APPROVE "own review; tests pass" >/dev/null
eq "the security-reviewer role exists" "$(yes_no test -f "$P/harness/roles/security-reviewer.md")" "yes"
eq "and F001 has no report of its own" "$(exists security-reviewer_F001.md)" "no"
ok "done F001 (high, approved, no security-reviewer required)" F done F001 "x"
eq "F001 is merged into the integration branch" "$(cat "$INTD/src/a.txt")" "F001 built"
eq "F001 is not recorded as reviewed on its own" "$(exists int_own)" "no"
eq "so the combined final check is required" "$(own F001)" "no"
B close >/dev/null 2>&1
ok "batch.sh final" B final; hasnt "does not skip the combined check" "No combined final check"; has "lists F001's criterion" "F001.1"
fi

if want 44; then
echo "== 44. 1.6.0: a low task on the branch keeps the final check, even after its risk is raised =="
if high_setup "mixed app" low high; then
echo "F002 built" > "$P/.worktrees/F002/src/b.txt"; echo "F001 built" > "$P/.worktrees/F001/src/a.txt"
built F001; F docs F001 none "none" >/dev/null; rep security-reviewer B001 $T4 "PASS" "F001"
ok "done F001 (low, deferred to the final check)" F done F001 "a"
F sync F002 >/dev/null 2>&1
own_done F002 b.txt
eq "only F002 is recorded as reviewed on its own" "$(tr -d '\r' < "$P/harness/progress/int_own" | cut -f 1)" "F002"
B close >/dev/null 2>&1
ok "batch.sh final" B final; hasnt "the final check is needed" "No combined final check"; has "lists the low task's criterion" "F001.1"
printf '2026-01-01\trisk\tF001\thigh raised later\n' >> "$P/harness/progress/scores.tsv"
eq "raised to high later: still not reviewed on its own" "$(own F001 F002)" "no"
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"; rm -f "$RUNS"
no "close --pr still wants the report" B close --pr; has "names the report" "no final check report"
eq "nothing moved" "$(yes_no test -e "$RUNS") $(git -C "$P" rev-parse main) $(exists integration.tsv)" "no $USER0 yes"
fi
fi

if want 45; then
echo "== 45. 1.7.0: where the time goes (progress/timing.tsv, score.sh --time) =="
P="$(mkproj "timing app")" || exit 1
cfg "$P" 'SERIAL_RESOURCES="e2e"'; save "serial resource"
F add "Login" "locks after five tries" >/dev/null
ok "start F001" F start F001
TM="$P/harness/progress/timing.tsv"
sc0="$(tr -d '\r' < "$P/harness/progress/scores.tsv" 2>/dev/null | wc -l | tr -d ' ')"
ok "check F001" F check F001
eq "a check run is timed: kind, id, exit 0" "$(tail -n 1 "$TM" | cut -f 2,3,6)" "check	F001	0"
eq "run and wait are whole seconds" "$(tail -n 1 "$TM" | cut -f 4,5 | grep -cE '^[0-9]+	[0-9]+$')" "1"
echo "broken" > "$P/fail.flag"; no "a failing check" F check F001; rm -f "$P/fail.flag"
eq "a failing run is timed with its exit code" "$(tail -n 1 "$TM" | cut -f 2,6)" "check	1"
ok "a serial run" F serial F001 e2e -- true
eq "a serial run is timed under its resource" "$(tail -n 1 "$TM" | cut -f 2,3,6)" "serial:e2e	F001	0"
no "a failing serial run" F serial F001 e2e -- false
eq "with its exit code" "$(tail -n 1 "$TM" | cut -f 2,6)" "serial:e2e	1"
printf 'Built.\n' > "$P/harness/progress/impl_F001.md"; at $T1 "$P/harness/progress/impl_F001.md"
ok "review F001" F review F001 APPROVE "fine"
eq "the gap from the implementer's report to the verdict" "$(tail -n 1 "$TM" | cut -f 2,3,6)" "review_gap	F001	0"
eq "a gap of years for a report from 2005" "$(tail -n 1 "$TM" | awk -F '\t' '{ print ($4 > 31536000) ? "yes" : "no" }')" "yes"
eq "scores.tsv gets no timing rows" "$(tr -d '\r' < "$P/harness/progress/scores.tsv" | awk -F '\t' '$2 ~ /^(check|serial:e2e|review_gap|timing)$/' | wc -l | tr -d ' ')" "0"
eq "the failing check still counts one attempt, as before" "$(TL "attempts_since_start F001")" "1"
ok "score.sh --time" bash "$P/harness/bin/score.sh" --time
has "the table" "Where the time went"; has "a row per kind" "serial:e2e"; has "the review gap" "review_gap"; has "the busiest feature" "F001"
ok "score.sh --time --short" bash "$P/harness/bin/score.sh" --time --short
has "one summary line" "Time (last 6 months): tests and serial runs"
no "score.sh --time --months x" bash "$P/harness/bin/score.sh" --time --months x
rm -f "$TM"; ok "nothing measured" bash "$P/harness/bin/score.sh" --time; has "says so" "Nothing measured yet"
fi

if want 46; then
echo "== 46. 1.7.0: the pre-review gate (feature.sh ready, 0 AI tokens before a reviewer) =="
P="$(mkproj "ready app")" || exit 1
PL="$SCR/pre ready app"
cfg "$P" 'PRE_REVIEW="yes"' "PRE_REVIEW_COMMAND='echo lint >> \"$PL\"; [ ! -f lint.flag ]'"; save "pre-review on"
F add "Login" "locks after five tries" >/dev/null; F add "Screen" "shows the name" >/dev/null
ok "start F001" F start F001
echo "F001 work" > "$P/src/a.txt"
no "review before ready is refused" F review F001 APPROVE "fine"; has "says why" "is not ready for a review"; has "names the command" "feature.sh ready F001"
no "ready without impl_F001.md" F ready F001; has "asks for the implementer's report" "impl_F001.md"
printf 'Built.\n' > "$P/harness/progress/impl_F001.md"
no "ready without Checks run:" F ready F001; has "asks for the list" "Checks run:"
printf 'Built.\nChecks run:\n- bash test.sh: pass\n' > "$P/harness/progress/impl_F001.md"
touch "$P/lint.flag"; rm -f "$PL"
no "a failing PRE_REVIEW_COMMAND" F ready F001; has "says no reviewer is needed yet" "No reviewer is needed yet"
eq "it ran once" "$(wc -l < "$PL" | tr -d ' ')" "1"
eq "nothing recorded" "$(exists ready_F001)" "no"
eq "timed as precheck, failed" "$(tail -n 1 "$P/harness/progress/timing.tsv" | cut -f 2,3,6)" "precheck	F001	1"
rm -f "$P/lint.flag"
printf 'gate-x\tfalse\n' > "$P/harness/checks.tsv"
no "a failing approved check" F ready F001; has "names it" "approved check fails"; eq "still nothing recorded" "$(exists ready_F001)" "no"
rm -f "$P/harness/checks.tsv"
ok "ready F001" F ready F001; has "says ready" "READY for review: F001"
eq "the record is written" "$(exists ready_F001)" "yes"
eq "the diff summary is written" "$(exists diffsum_F001.md)" "yes"
has_in() { case "$(cat "$1")" in *"$2"*) pass;; *) fail "$3: $1 lacks '$2'";; esac; }
has_in "$P/harness/progress/diffsum_F001.md" "src/a.txt" "the summary names the changed file"
has_in "$P/harness/progress/diffsum_F001.md" "bash test.sh: pass" "the summary repeats Checks run"
has_in "$P/harness/progress/diffsum_F001.md" "do not run again" "the summary says what not to rerun"
ok "review after ready" F review F001 APPROVE "fine"
echo "more" >> "$P/src/a.txt"
no "a change after ready needs ready again" F review F001 APPROVE "fine"; has "says files changed" "files changed since"
ok "ready again" F ready F001
cfg "$P" "PRE_REVIEW_COMMAND='true'"
no "a changed PRE_REVIEW_COMMAND needs ready again" F review F001 APPROVE "fine"; has "says the command changed" "changed since"
ok "ready with the new command" F ready F001
cfg "$P" "PRE_REVIEW_COMMAND='echo x > src/fmt.txt'"
no "a command that changes files records nothing" F ready F001; has "says files changed" "changed files"
rm -f "$P/src/fmt.txt"; cfg "$P" "PRE_REVIEW_COMMAND='true'"
ok "ready" F ready F001; ok "review" F review F001 APPROVE "fine"
cfg "$P" 'PRE_REVIEW="no"'
echo "even more" >> "$P/src/a.txt"
ok "PRE_REVIEW=no: review without ready, as before" F review F001 APPROVE "fine"
cfg "$P" 'PRE_REVIEW="yes"'
# UI files need a UI check in Checks run:
F docs F001 none "none" >/dev/null; ok "done F001" F done F001 "x"
ok "start F002" F start F002
mkdir -p "$P/src/components"; echo "<b>name</b>" > "$P/src/components/Name.tsx"
printf 'Built.\nChecks run:\n- bash test.sh: pass\n' > "$P/harness/progress/impl_F002.md"
no "a screen change without a UI check" F ready F002; has "asks for a UI or e2e check" "names no UI, layout, end-to-end"
printf 'Built.\nChecks run:\n- bash test.sh: pass\n- playwright e2e name.spec: pass\n' > "$P/harness/progress/impl_F002.md"
ok "with an e2e check named" F ready F002
printf 'Built.\nChecks run:\n- bash test.sh: pass\n- e2e: could not run, no browser on this machine\n' > "$P/harness/progress/impl_F002.md"
ok "or with why it could not run" F ready F002
fi

if want 47; then
echo "== 47. 1.7.0: QUICK_TEST_COMMAND while building; the full TEST_COMMAND before every merge =="
P="$(mkproj "quick app")" || exit 1
QL="$SCR/quick log"
cfg "$P" "TEST_COMMAND='echo full >> \"$QL\"; bash test.sh'" "QUICK_TEST_COMMAND='echo \"quick \$HX_CHANGED\" >> \"$QL\"; [ ! -f quick.flag ]'"; save "quick tests"
F add "Login" "locks after five tries" >/dev/null
ok "start F001" F start F001; rm -f "$QL"
ok "check with nothing changed yet" F check F001; has "says why the full command runs" "no changed file yet"
eq "the full command ran" "$(tail -n 1 "$QL")" "full"
echo "F001 work" > "$P/src/a.txt"
ok "check after a change" F check F001; has "says quick" "PASS (quick:"; has "says done runs the full tests" "done runs the full TEST_COMMAND"
eq "only the quick command ran, with the changed file" "$(tail -n 1 "$QL")" "quick src/a.txt"
eq "the file list is there too" "$(tr -d '\r' < "$P/harness/progress/.changed_F001")" "src/a.txt"
eq "timed as quick" "$(tail -n 1 "$P/harness/progress/timing.tsv" | cut -f 2,3)" "quick	F001"
touch "$P/quick.flag"; no "a failing quick run" F check F001; rm -f "$P/quick.flag"
eq "counts as an attempt, like a failing check" "$(TL "attempts_since_start F001")" "1"
echo '{}' > "$P/package.json"
ok "a dependency file changed" F check F001; has "says why" "package.json changed"
eq "the full command ran" "$(tail -n 1 "$QL")" "full"
rm -f "$P/package.json"
F docs F001 none "none" >/dev/null; F review F001 APPROVE "fine" >/dev/null; rm -f "$QL"
F docs F001 none "none" >/dev/null; ok "done F001" F done F001 "x"
eq "done ran the full TEST_COMMAND, never the quick one" "$(tr -d '\r' < "$QL" | sort -u | tr '\n' ' ')" "full "
fi

if want 48; then
echo "== 48. 1.7.0: lanes of a serial resource (SERIAL_RESOURCES=\"e2e:2\") =="
P="$(mkproj "lanes app")" || exit 1
cfg "$P" 'SERIAL_RESOURCES="e2e:2 db"'; save "two e2e lanes"
F add "Login" "locks after five tries" >/dev/null
ok "start F001" F start F001
eq "bare names for every other reader" "$(TL 'echo "$SERIAL_RESOURCES"')" "e2e db"
eq "lanes_of" "$(TL 'echo "$(lanes_of e2e) $(lanes_of db) $(lanes_of other)"')" "2 1 1"
eq "is_serial still knows e2e" "$(yes_no TL 'is_serial e2e')" "yes"
LL="$SCR/lanes log"; GO="$SCR/lanes go"; rm -f "$LL" "$GO"
cat > "$SCR/lane.sh" <<'EOS'
#!/usr/bin/env bash
# lane.sh <tag> <log> <release file> — log the start with the lane, wait for the file
echo "$1 lane $HX_LANE $HX_LANE_e2e" >> "$2"; n=0
while [ ! -f "$3" ] && [ "$n" -lt 600 ]; do sleep 0.2; n=$((n + 1)); done
EOS
ZL() { HX_SLOT_WAIT="${SW:-120}" F serial "$@"; }
ZL F001 e2e -- bash "$SCR/lane.sh" A "$LL" "$GO" >/dev/null 2>&1 & pa=$!
n=0; while [ "$(grep -c . "$LL" 2>/dev/null || echo 0)" -lt 1 ] && [ "$n" -lt 300 ]; do sleep 0.2; n=$((n + 1)); done
ZL F001 e2e -- bash "$SCR/lane.sh" B "$LL" "$GO" >/dev/null 2>&1 & pb=$!
n=0; while [ "$(grep -c . "$LL" 2>/dev/null || echo 0)" -lt 2 ] && [ "$n" -lt 300 ]; do sleep 0.2; n=$((n + 1)); done
eq "two runs of e2e at once, one per lane" "$(sort "$LL" | tr '\n' '|')" "A lane 1 1|B lane 2 2|"
SW=0 no "a third waits for a lane (none free: exit 75)" ZL F001 e2e -- true
eq "exit 75" "$RC" "75"; has "says no free e2e" "no free e2e"
ok "db, a bare name, runs meanwhile with lane 1" ZL F001 db -- 'echo "db $HX_LANE"'; has "lane 1" "db 1"
touch "$GO"; wait "$pa" "$pb"
eq "both lanes are free again" "$(ls -d "$P"/harness/progress/.serial.e2e.* 2>/dev/null | wc -l | tr -d ' ')" "0"
ok "a run inside a run keeps its lane" ZL F001 e2e -- "bash '$P/harness/bin/feature.sh' serial F001 e2e -- 'echo inner \$HX_LANE'; echo outer \$HX_LANE"
has "the inner run says lane 1" "inner 1"; has "the outer too" "outer 1"
eq "timed with the queue apart" "$(tail -n 1 "$P/harness/progress/timing.tsv" | cut -f 2)" "serial:e2e"
cfg "$P" 'SERIAL_RESOURCES="e2e:x"'
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "doctor: a lane count must be a number" "the number of lanes, 1 to 32"
cfg "$P" 'SERIAL_RESOURCES="e2e:99"'
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "doctor: at most 32 lanes" "1 to 32 lanes"
fi

if want 49; then
echo "== 49. 1.7.0: WSL route helpers (the Windows half is in tests/windows.sh) =="
P="$(mkproj "wsl app")" || exit 1
eq "drive paths to /mnt" "$(TL 'for x in "C:\\A b\\c" C:/x /d/y /usr/z; do _hx_mnt "$x" && printf "%s|" "$REPLY" || printf "no|"; done')" "/mnt/c/A b/c|/mnt/c/x|/mnt/d/y|no|"
eq "/mnt paths back to drive paths" "$(TL 'for x in /mnt/c/A /mnt/d /tmp/x; do _hx_win "$x"; printf "%s|" "$REPLY"; done')" "C:/A|D:/|/tmp/x|"
eq "a pid line names its runtime" "$(TL 'HX_RT=wsl; pid_line; echo "${REPLY#* }"')" "wsl"
eq "an old pid line without a runtime: a dead pid is dead" "$(TL 'owner_alive 999999 && echo alive || echo dead')" "dead"
eq "a pid of the other runtime counts as alive (never taken over)" "$(TL 'HX_RT=wsl; owner_alive "999999 msys" && echo alive || echo dead')" "alive"
eq "a dead pid of this runtime is dead" "$(TL 'HX_RT=wsl; owner_alive "999999 wsl" && echo alive || echo dead')" "dead"
eq "proj_sh outside WSL runs the command there" "$(TL 'mkdir -p "$PROJECT_DIR/sub"; proj_sh "$PROJECT_DIR/sub" "basename \"\$PWD\"; exit 4"; echo "rc=$?"' | tr '\n' ' ')" "sub rc=4 "
# Git Bash without a usable WSL: the probe records why, once, and the script runs where it is.
OUT="$(cd "$P" && MSYSTEM=MINGW64 PATH="/usr/bin:/bin" bash harness/bin/feature.sh list 2>&1)"; eq "MSYSTEM without wsl.exe: the script still runs" "$?" "0"
eq "the probe says why" "$(cut -f1,3 "$P/harness/progress/.wsl_ok" 2>/dev/null)" "no	wsl.exe not found"
rm -f "$P/harness/progress/.wsl_ok"
( cd "$P" && HX_WSL=0 MSYSTEM=MINGW64 bash harness/bin/feature.sh list >/dev/null 2>&1 ); eq "HX_WSL=0: no probe at all" "$([ -f "$P/harness/progress/.wsl_ok" ] && echo probed || echo none)" "none"
cfg "$P" 'RUN_IN_WSL="no"'
( cd "$P" && MSYSTEM=MINGW64 bash harness/bin/feature.sh list >/dev/null 2>&1 ); eq "RUN_IN_WSL=\"no\": no probe at all" "$([ -f "$P/harness/progress/.wsl_ok" ] && echo probed || echo none)" "none"
eq "the .wsl_ok record is not saved in git" "$(cd "$P" && git check-ignore -q harness/progress/.wsl_ok && echo ignored)" "ignored"
fi

if want 50; then
echo "== 50. install-main: a standalone Main Orchestrator =="
# A source with a brain in use and private local files: none of it may reach the new one.
MS="$SCR/Source Main"; mkdir -p "$MS/brain/skills/secret" "$MS/.claude/worktrees/x"
cp -R "$SRC/bin" "$SRC/package" "$SRC/hm.cmd" "$SRC/AGENTS.md" "$SRC/CLAUDE.md" "$SRC/INSTALL.md" "$SRC/.gitignore" "$SRC/.gitattributes" "$MS/"
cp -R "$SRC/.claude/skills" "$MS/.claude/"
printf '# name\tpath\tversion\tinstalled\nSENTINEL\t/nowhere\t1.0.0\t2026-01-01\n' > "$MS/brain/registry.tsv"
printf -- '- G0001 | 2026-01-01 | SENTINEL | x | SENTINEL lesson\n' > "$MS/brain/lessons.md"
echo SENTINEL > "$MS/brain/skills/secret/SKILL.md"
echo '{"SENTINEL": 1}' > "$MS/.claude/settings.local.json"; echo SENTINEL > "$MS/.claude/worktrees/x/f"; echo SENTINEL > "$MS/bin/left.tmp"
IM() { bash "$MS/bin/hm.sh" install-main "$@" < /dev/null; }
tree() { ( cd "$1" && find . -type f -exec cksum {} + | LC_ALL=C sort -k 3 ) | cksum; }
src0="$(tree "$MS")"

no "no target is refused" IM; has "says how to use it" "usage: install-main.sh"
no "an unknown option is refused" IM "$SCR/x" --nope
no "a parent folder that does not exist is refused (typing slip)" IM "$SCR/no such/Harness" --yes; has "names the parent" "no such"
O="$SCR/New Apps/Harness"; mkdir -p "$SCR/New Apps"
ok "dry run for a folder that does not exist yet" IM "$O" --dry-run
has "the plan names the script files" "bin/"; has "and the empty brain" "brain/"; has "says nothing changed" "nothing was changed"
eq "the dry run created nothing" "$([ -e "$O" ] && echo made || echo none)" "none"
no "without --yes and without a terminal nothing is applied" IM "$O"; eq "exit 3, like install" "$RC" "3"
eq "still nothing there" "$([ -e "$O" ] && echo made || echo none)" "none"
ok "a new Main Orchestrator" IM "$O" --yes
eq "every core file is there" "$(for f in bin/hm.sh bin/install-main.sh package/harness/VERSION package/harness/.gitignore hm.cmd AGENTS.md CLAUDE.md INSTALL.md .gitignore .gitattributes .claude/skills/harness/SKILL.md; do [ -f "$O/$f" ] || printf '%s ' "$f"; done)" ""
eq "package/ is the same" "$(diff -r "$MS/package" "$O/package" 2>&1)" ""
eq "the scripts stay executable" "$([ -x "$O/bin/install.sh" ] && echo yes)" "yes"
eq "brain/ exists and is empty" "$([ -d "$O/brain" ] && ls -A "$O/brain" | wc -l | tr -d ' ')" "0"
eq "nothing private came along" "$(grep -rl SENTINEL "$O" 2>/dev/null)" ""
eq "no local settings, worktrees or temporary files" "$(find "$O" -name 'settings.local.json' -o -name worktrees -o -name '*.tmp')" ""
eq "the source is unchanged" "$(tree "$MS")" "$src0"
ok "the new one runs: status" bash "$O/bin/hm.sh" status; has "with no projects" "0 project(s) registered"
NP="$SCR/New Apps/app"; mkdir -p "$NP"; printf 'echo ok\n' > "$NP/test.sh"; ( cd "$NP" && git init -q -b main && git add -A && git commit -q -m init )
ok "and installs the harness in a project" env HX_REGISTER_TEMP=1 bash "$O/bin/hm.sh" install "$NP" --test-cmd "bash test.sh" --yes
eq "registered in its own brain, next to it" "$(grep -c '\.\./app' "$O/brain/registry.tsv")" "1"
eq "and not in the source's" "$(tree "$MS")" "$src0"

# Upgrade: the brain stays byte for byte, replaced files are kept aside, added files stay.
printf 'my lesson\r\nno final newline' > "$O/brain/lessons.md"; b0="$(tree "$O/brain")"
ok "a second run finds nothing to do" IM "$O" --yes; has "says so" "Nothing to change"
echo "my note" >> "$O/AGENTS.md"; echo "my role" > "$O/package/harness/roles/my-role.md"
echo 1.0.0 > "$O/package/harness/VERSION"; rm "$O/bin/report.sh"
ok "an upgrade" IM "$O" --dry-run; has "names both versions" "1.0.0 -> $(tr -d '\r\n' < "$MS/package/harness/VERSION")"
has "lists a replaced file" "update  AGENTS.md"; has "lists a missing file" "create  bin/report.sh"; has "lists the user's own file as kept" "package/harness/roles/my-role.md"
eq "the dry run left the old version" "$(cat "$O/package/harness/VERSION")" "1.0.0"
ok "apply the upgrade" IM "$O" --yes
eq "AGENTS.md is the new one" "$(cmp "$MS/AGENTS.md" "$O/AGENTS.md" && echo same)" "same"
eq "the replaced copy is kept in .upgrade-backup" "$(cat "$O"/.upgrade-backup/*/AGENTS.md 2>/dev/null | tail -n 1)" "my note"
eq "the user's added role stays" "$(cat "$O/package/harness/roles/my-role.md")" "my role"
eq "brain/ is byte for byte the same" "$(tree "$O/brain")" "$b0"
eq "a git repository ignores the backup" "$(cd "$O" && git init -q . && git check-ignore -q .upgrade-backup/x && echo ignored)" "ignored"
# its own global checks stay; only causes it never had are added
OG="$O/package/harness/global-checks.tsv"; cp "$MS/package/harness/global-checks.tsv" "$SCR/g50"
printf 'own-global\ttrue\t2026-12-20\n' >> "$OG"; printf 'retired-one\tx\tx\ttrue\n' > "$O/brain/promoted-checks.tsv"
ok "an upgrade with global checks of its own" IM "$O" --yes; eq "keeps them" "$(grep -c '^own-global' "$OG")" "1"
printf 'from-source\ttrue\t2026-12-20\nretired-one\ttrue\t2026-12-20\n' >> "$MS/package/harness/global-checks.tsv"
ok "a source with new ones" IM "$O" --yes; eq "adds the new one, keeps its own, not one it retired" "$(grep -v '^#' "$OG" | cut -f 1 | tr '\n' ' ')" "own-global from-source "
cp "$SCR/g50" "$MS/package/harness/global-checks.tsv"
echo 99.0.0 > "$O/package/harness/VERSION"
no "a newer Main Orchestrator is not downgraded" IM "$O" --yes; has "says which is newer" "99.0.0"
cp "$MS/package/harness/VERSION" "$O/package/harness/VERSION"

# The guard: a folder that directly contains projects.
PF="$SCR/Parent"; mkdir -p "$PF/shop/.git" "$PF/docs"
no "a folder with a git project in it is refused" IM "$PF" --yes
has "recommends its own folder" "$PF/Harness"; has "names the project" "shop"; has "names the override" "--allow-projects"
eq "nothing was written" "$(ls -A "$PF" | tr '\n' ' ')" "docs shop "
no "the dry run is refused too" IM "$PF" --dry-run
PF2="$SCR/Parent2"; mkdir -p "$PF2/a/harness"; echo 1.0.0 > "$PF2/a/harness/VERSION"
no "a project known by its harness" IM "$PF2" --yes; has "recommends its own folder" "$PF2/Harness"
PF3="$SCR/Parent3"; mkdir -p "$PF3/a"; echo '{}' > "$PF3/a/package.json"
no "a project known by its package.json" IM "$PF3" --yes; has "recommends its own folder" "$PF3/Harness"
no "a folder that already has an orchestrator next to its projects" IM "$SCR/New Apps" --yes; has "points at that one" "already has a Main Orchestrator: $O"
ok "the recommended folder works" IM "$PF/Harness" --yes
ok "--allow-projects overrides the guard" IM "$PF3" --allow-projects --yes
has "and says what it means" "every project below"
eq "installed beside the project" "$([ -f "$PF3/bin/hm.sh" ] && [ "$(ls -A "$PF3/a")" = package.json ] && echo yes)" "yes"
rm "$PF3/bin/report.sh"; ok "its upgrade needs no override" IM "$PF3" --yes

# Never on top of something else.
no "the source itself" IM "$MS" --yes; has "says so" "this Main Orchestrator itself"
no "a folder inside the source" IM "$MS/docs2" --yes
no "a project (it has code)" IM "$PF3/a" --yes; has "says it is a project" "is a project"
CF="$SCR/Conflict"; mkdir -p "$CF"; echo "my rules" > "$CF/AGENTS.md"
no "files of the same name that are not ours" IM "$CF" --yes; has "names the file" "AGENTS.md"
eq "they are untouched" "$(cat "$CF/AGENTS.md") $(ls -A "$CF")" "my rules AGENTS.md"
no "a project's harness folder (the same folder as Harness on Windows)" IM "$NP/harness" --yes
echo x > "$SCR/afile"; no "a file is not a folder" IM "$SCR/afile" --yes

# A Main Orchestrator is never taken for a project by the other commands.
( cd "$PF/Harness" && git init -q -b main && git add -A && git commit -q -m main )
OUT="$(bash "$MS/bin/scan.sh" "$PF" 2>&1)"; eq "scan skips it" "$(printf '%s\n' "$OUT" | grep '^Harness ' | awk '{print $2}')" "skip"
OUT="$(bash "$MS/bin/install-all.sh" "$PF" 2>&1)"; has "install-all leaves it alone" "Harness: a Main Orchestrator"
no "install refuses it" bash "$MS/bin/install.sh" "$PF/Harness" --yes; has "points to install-main" "install-main"
fi

# ---- 1.8.0: global checks, proposals at close, the integration-branch guard, sync-all ----
GHEAD='# Global checks'
# gck <cause> <command> — add a global check to project P as an upgrade would leave it (committed)
gck() { printf '%s\t%s\t2026-12-20\n' "$1" "$2" >> "$P/harness/global-checks.tsv"; save "global check $1"; }
DOC() { OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; }

if want 51; then
echo "== 51. 1.8.0: the global and the project checks both run, merged by cause, and are protected =="
P="$(mkproj "global app")" || exit 1
CKF="$P/harness/checks.tsv"; GCF="$P/harness/global-checks.tsv"
eq "a new project gets the file, with no check in it" "$(yes_no test -f "$GCF") $(grep -vc '^#' "$GCF")" "yes 0"
eq "run_checks passes without any check" "$(TL "run_checks '$P' && echo pass")" "pass"
gck no-marker '! grep -rq XMARK src'
echo XMARK > "$P/src/a.txt"
OUT="$(TL "run_checks '$P'" 2>&1)"; RC=$?; eq "a global check fails" "$RC" "1"; has "and is named" "check no-marker failed (exit 1)"
printf 'own-rule\tfalse\t2026-12-20\n' > "$CKF"; echo one > "$P/src/a.txt"
OUT="$(TL "run_checks '$P'" 2>&1)"; has "the project's checks run too" "check own-rule failed"
L51="$SCR/ran51"; rm -f "$L51"
printf 'no-marker\techo project >> "%s"\t2026-12-20\n' "$L51" > "$CKF"; gck other-rule "echo global >> \"$L51\""
ok "the same cause in both files" TL "run_checks '$P'"
eq "runs once, the project's line; other global checks still run" "$(tr '\n' ' ' < "$L51")" "project global "
DOC; has "doctor lists the global check" "global automatic check 'other-rule'"; has "and says which one the project replaced" "replaced by this project's own"
printf 'crlf-rule\ttrue\t2026-12-20\r\n' >> "$GCF"; ok "Windows line endings" TL "run_checks '$P'"
cp "$GCF" "$SCR/g51"; printf 'not a check line\n' >> "$GCF"
no "a malformed global line fails closed" TL "run_checks '$P'"; has "names the file" "global-checks.tsv"
no "doctor reports it as a problem" bash "$P/harness/bin/doctor.sh"; has "doctor names the file" "harness/global-checks.tsv line"
cp "$SCR/g51" "$GCF"; rm -f "$CKF"; save "checks"
# the pre-review record and done
s1="$(TL '_pre_sum; echo $REPLY')"; gck third-rule true
eq "a new global check makes an earlier ready record stale" "$([ "$s1" = "$(TL '_pre_sum; echo $REPLY')" ] && echo same || echo changed)" "changed"
F add "One" >/dev/null; F add "Two" >/dev/null; F add "Three" >/dev/null; F add "Four" >/dev/null
F start F001 >/dev/null; echo XMARK > "$P/src/a.txt"; finish_ok F001
no "done refuses on a failing global check" F done F001 "x"; has "names it" "check no-marker failed"
echo fine > "$P/src/a.txt"; cp "$GCF" "$SCR/g51"; grep -v no-marker "$SCR/g51" > "$GCF"
no "done refuses when the feature changed the global checks" F done F001 "x"; has "names the file" "harness/global-checks.tsv changed"
cp "$SCR/g51" "$GCF"; ok "done once it is put back" F done F001 "x"; save done1
# an upgrade in the middle of a feature in the main folder
F start F002 >/dev/null; finish_ok F002
printf 'from-main\ttrue\t2026-12-20\n' >> "$M/package/harness/global-checks.tsv"; cp "$M/package/harness/global-checks.tsv" "$GCF"
eq "the project knows its main harness" "$(yes_no test -s "$P/harness/.main")" "yes"
ok "a global file that is the main harness's own copy is accepted" F done F002 "x"; save done2
F start F003 >/dev/null; finish_ok F003; tr -d '\n' < "$P/harness/progress/checksbase_F003" >/dev/null
head -n 1 "$P/harness/progress/checksbase_F003" > "$SCR/cb"; cp "$SCR/cb" "$P/harness/progress/checksbase_F003"; echo '# x' >> "$GCF"
ok "a start record from 1.7.0 (one checksum) still finishes" F done F003 "x"
git -C "$P" checkout -q -- harness/global-checks.tsv; save done3
cp "$SRC/package/harness/global-checks.tsv" "$M/package/harness/global-checks.tsv"
# a feature in its own worktree
cfgc "$P" 'PARALLEL=2'; F start F004 --worktree >/dev/null
echo 'x-rule	true' >> "$P/.worktrees/F004/harness/global-checks.tsv"; finish_ok F004
no "a feature branch may not change the global checks" F done F004 "x"; has "names the file" "harness/global-checks.tsv changed on F004's branch"
eq "a worktree feature records the main folder's check files at start" "$(wc -l < "$P/harness/progress/checksbase_F004" | tr -d ' ')" "2"
# install: harness-owned
cp "$GCF" "$SCR/g51"; P2="$(mkproj "owned app")" || exit 1; echo 'mine	true' >> "$P2/harness/global-checks.tsv"
OUT="$(bash "$M/bin/install.sh" "$P2" --dry-run 2>&1)"; has "an upgrade replaces the file" "update  harness/global-checks.tsv"
P="$P2"; save mine; F add "One" >/dev/null; F start F001 >/dev/null
bash "$M/bin/install.sh" "$P" --yes --allow-dirty >/dev/null 2>&1; save upgraded
printf 'newer-rule\ttrue\t2026-12-20\n' >> "$M/package/harness/global-checks.tsv"; finish_ok F001
ok "an upgrade during a feature, then a newer main harness: done still works" F done F001 "x"
cp "$SRC/package/harness/global-checks.tsv" "$M/package/harness/global-checks.tsv"
cfg "$P" 'DOC_PASS_MODE="per_pr"' 'PARALLEL=2'; save cfg; F add "Two" >/dev/null; F add "Three" >/dev/null; mkscout F002 low "src/a.txt"; mkscout F003 low "src/b.txt"; open_batch F002
echo two > "$P/.worktrees/F002/src/a.txt"; finish_ok F002
LRN check propose late-rule true "x" >/dev/null; LRN check approve late-rule >/dev/null
ok "an approval during a worktree feature does not block done" F done F002 "x"
save "approved check"; ok "close" B close; LRN check approve late-rule false >/dev/null; printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"; save late
no "close --pr without the final check runs the approved checks too" B close --pr; has "names it" "check late-rule failed"
fi

if want 52; then
echo "== 52. 1.8.0: learn.sh check: scopes, approve --global, dismiss =="
P="$(mkproj "scope app")" || exit 1
CPF="$P/harness/memory/check-proposals.md"; CKF="$P/harness/checks.tsv"; GCF="$P/harness/global-checks.tsv"
c4() { tr -d '\r' < "$CKF" | awk -F '\t' -v c="$1" '$1 == c { print $2 "|" $4 }'; }
ok "propose without a scope" LRN check propose plain-rule "true" "as before 1.8.0"; blk plain-rule; inblk "is project" "Scope: project"
ok "propose --scope global" LRN check propose --scope global wide-rule '! grep -rq "a\b" src' "every project has this"
blk wide-rule; inblk "the scope" "Scope: global"; inblk "the command, backslash kept" 'Command: ! grep -rq "a\b" src'; inblk "the reason" "Why: every project has this"
ok "propose --scope workflow" LRN check propose --scope workflow flow-rule "true" "fix the script"; blk flow-rule; inblk "the scope" "Scope: workflow"
no "another scope is refused" LRN check propose --scope world bad-rule "true" "x"; has "names the three" "global, project or workflow"
eq "nothing is active yet" "$(yes_no test -e "$CKF")" "no"
DOC; has "doctor shows the scope" "wide-rule"; has "and the way to dismiss" "check dismiss"
ok "list" LRN check list; has "list shows the scope" "global"
ok "approve" LRN check approve plain-rule; eq "plain line" "$(c4 plain-rule)" "true|"
ok "approve --global" LRN check approve --global wide-rule
eq "active here at once, marked in the protected file" "$(c4 wide-rule)" '! grep -rq "a\b" src|global'
blk wide-rule; inblk "the block: scope" "Scope: global"; inblk "the block: status" "Status: approved-global $(date +%Y-%m-%d)"
has "says how it reaches the others" "sync"
ok "approve --global on a check approved for the project" LRN check approve --global plain-rule; eq "now marked" "$(c4 plain-rule)" "true|global"
eq "still one line" "$(grep -c '^plain-rule' "$CKF")" "1"
no "twice is refused" LRN check approve --global plain-rule
LRN check propose late-opt --scope global "test -d src" "x" >/dev/null; blk late-opt; inblk "--scope after the cause" "Scope: global"
ok "--global after the cause" LRN check approve late-opt --global; eq "is the option, never the command" "$(c4 late-opt)" "test -d src|global"
no "an unknown option is refused" LRN check approve plain-rule --everywhere
no "too many arguments are refused" LRN check approve plain-rule a b
no "another absolute path" LRN check approve --global plain-rule "test ! -e /opt/acme/x"
LRN check propose scope-app-rule true "x" >/dev/null; mv "$P" "$SCR/scope-app"; P="$SCR/scope-app"; CPF="$P/harness/memory/check-proposals.md"; CKF="$P/harness/checks.tsv"; GCF="$P/harness/global-checks.tsv"
no "a cause with the project's name is not for every project" LRN check approve --global scope-app-rule; has "says why" "project's name"
LRN check propose --scope global path-rule 'test -f /home/me/x' "x" >/dev/null
no "--global refuses an absolute path" LRN check approve --global path-rule; has "says why" "absolute path"
ok "approve with another command" LRN check approve --global path-rule "test -f src/a.txt"; eq "that one is stored" "$(c4 path-rule)" "test -f src/a.txt|global"
blk path-rule; inblk "in the block too" "Command: test -f src/a.txt"
ok "the user changes an approved command" LRN check approve plain-rule "test -d src"; eq "stored, for this project only" "$(c4 plain-rule)" "test -d src|"
no "a command on two lines is refused" LRN check approve plain-rule "$(printf 'a\nb')"
no "approve without a proposal" LRN check approve nobody-asked; has "says so" "no proposal"
no "dismiss wants a reason" LRN check dismiss flow-rule
ok "dismiss" LRN check dismiss flow-rule "the script now checks it"; blk flow-rule; inblk "the block says so" "Status: dismissed $(date +%Y-%m-%d): the script now checks it"
DOC; hasnt "doctor is quiet about it" "flow-rule"
no "an approved check is not dismissed" LRN check dismiss wide-rule "x"; has "points to reject" "check reject"
no "a dismissed one is not approved" LRN check approve flow-rule
LRN --cause flow-rule "it happened again" > "$SCR/o52" 2>&1; OUT="$(cat "$SCR/o52")"; has "the cause came back after a dismissal" "came back after it was dismissed"
blk flow-rule; inblk "it is proposed again" "Status: proposed"; eq "one block" "$(grep -c '^## flow-rule' "$CPF")" "1"
# a global check this project cannot pass: the user's own line replaces it
gck hard-rule false; LRN --cause hard-rule "one" >/dev/null 2>&1; LRN --cause hard-rule "two" >/dev/null 2>&1
eq "a cause with a global check is not proposed again" "$(yes_no grep -q '^## hard-rule' "$CPF")" "no"
no "the global check fails here" TL "run_checks '$P'"
ok "the user replaces it here" LRN check approve hard-rule "true"; ok "and it passes" TL "run_checks '$P'"
ok "reject still removes the project's line" LRN check reject hard-rule "gone"; has "says the global one still runs" "still runs here"; eq "gone" "$(c4 hard-rule)" ""
ok "a rejected cause: the advice it prints works" LRN check approve hard-rule "true"; ok "and the checks pass" TL "run_checks '$P'"; LRN check reject hard-rule "gone" >/dev/null
grep -v "^hard-rule" "$GCF" > "$SCR/g52"; cp "$SCR/g52" "$GCF"; save "no hard-rule"
# proposals written by 1.7.0: no scope, no command
printf '\n## old-rule\nLessons: L0001 L0002\nDate: 2026-12-19\nStatus: proposed\n' >> "$CPF"
ok "list reads an old proposal" LRN check list; has "as a project one" "old-rule"
no "an old proposal without a command" LRN check approve old-rule; has "asks for the command" "no command yet"
ok "approved with its command" LRN check approve old-rule "true"; blk old-rule; inblk "scope added" "Scope: project"
ok "a feature in progress: start" F add "One"; F start F001 >/dev/null; finish_ok F001
LRN check propose mid-rule true "x" >/dev/null; LRN check approve --global mid-rule >/dev/null
ok "an approval during a feature does not block done" F done F001 "x"
fi

if want 53; then
echo "== 53. 1.8.0: pending proposals are shown at close, and docs runs the checks first =="
if final_setup "ask app"; then
LRN check propose --scope global wide-rule "true" "seen in two projects" >/dev/null
LRN --cause twice-rule "one" >/dev/null 2>&1; LRN --cause twice-rule "two" >/dev/null 2>&1
LRN check propose gone-rule "true" "x" >/dev/null; LRN check dismiss gone-rule "fixed in the script" >/dev/null
ok "close" B close
has "lists the pending ones" "wide-rule"; has "command" "Command: true"; has "reason" "Why: seen in two projects"; has "scope" "Scope: global"
has "one without a command" "draft one first"; has "the three choices" "Global"; has "dismiss" "check dismiss"; has "never by itself" "Only the user decides"
hasnt "not a dismissed one" "gone-rule"
eq "close approved nothing" "$(yes_no test -e "$P/harness/checks.tsv")" "no"
gck stop-rule false
printf 'stop-rule\tfalse\t2026-12-20\n' > /dev/null
no "batch.sh docs runs the checks before the documenter" B docs; has "names the failure" "check stop-rule failed"; hasnt "prints no brief" "Docs to update"
git -C "$P" show HEAD~1:harness/global-checks.tsv > "$P/harness/global-checks.tsv"; save "undo"
ok "docs once they pass" B docs; has "the brief" "Docs to update"
B sync >/dev/null 2>&1
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
{ printf 'Covers: F001 F002\n\n| Criterion | Status | Evidence |\n|---|---|---|\n| F001.1 | SHIPPED | src/a.txt:1 |\n| F001.2 | SHIPPED | src/a.txt:1 |\n| F002.1 | SHIPPED | src/b.txt:1 |\n\nVerdict: PASS\n'; } > "$FIN"
cp "$INTD/harness/global-checks.tsv" "$SCR/g53"; printf 'sneak\ttrue\n' >> "$INTD/harness/global-checks.tsv"
no "close --pr: a changed global file is never committed as a document" B close --pr; has "names the rule" "global-checks.tsv"
git -C "$INTD" commit -qam sneak; touch "$FIN"
no "close --pr: nor taken from a commit on the integration branch" B close --pr; has "names the file" "harness/global-checks.tsv differs"
git -C "$INTD" revert --no-edit HEAD >/dev/null 2>&1; sleep 1; touch "$FIN"
B fix F001.1 "a gap" >/dev/null 2>&1; LRN --cause gap-rule "gap" >/dev/null 2>&1
echo fixed > "$INTD/src/a.txt"; printf 'sneak\ttrue\n' >> "$INTD/harness/global-checks.tsv"
no "fixed never commits the global checks" B fixed 1; has "names it" "global-checks.tsv"
cp "$SCR/g53" "$INTD/harness/global-checks.tsv"; ok "fixed without it" B fixed 1; sleep 1; touch "$FIN"
ok "close --pr" B close --pr; has "shows the pending ones again" "wide-rule"; has "and asks for new ones" "a fast one-line command"
fi
fi

if want 54; then
echo "== 54. 1.8.0: the integration branch is kept while work still hangs on it =="
if high_setup "guard app" high low; then
own_done F001 a.txt; F park F002 "waits for the user" >/dev/null
ok "close the batch" B close
printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"; rm -f "$RUNS"
no "close --pr refuses while a parked feature started from the branch" B close --pr
has "names the feature" "F002"; has "names the branch" "harness/pr-B001"; has "says what to do" "rollback F002"
eq "nothing moved, no test ran, everything is still there" "$(git -C "$P" rev-parse main) $(yes_no test -e "$RUNS") $(exists integration.tsv) $(branch_there harness/pr-B001) $(yes_no test -e "$INTD/.git")" "$USER0 no yes yes yes"
no "int_remove refuses as well" TL int_remove; has "names the feature" "F002"
eq "and removed nothing" "$(exists integration.tsv) $(branch_there harness/pr-B001) $(yes_no test -e "$INTD/.git")" "yes yes yes"
no "cleanup refuses as well" B cleanup
rm -f "$P/harness/progress/parked_F002"; sed -i '/"F002"/s/"status": "pending"/"status": "in_progress"/' "$P/harness/features.json"
no "a feature in progress outside the batch" B close --pr; has "names it" "F002"
mv "$P/harness/progress/start_F002" "$SCR/s54"
no "a worktree in progress without its start record" B close --pr; has "names it too" "F002"
mv "$SCR/s54" "$P/harness/progress/start_F002"
F rollback F002 "later" >/dev/null 2>&1; LRN "a fixture lesson for the guard" >/dev/null 2>&1
ok "close --pr once nothing hangs on it" B close --pr
eq "the branch and folder are gone" "$(exists integration.tsv) $(branch_there harness/pr-B001) $(yes_no test -e "$INTD")" "no no no"
eq "the rolled-back work is kept" "$(git -C "$P" branch --list 'harness/rolled-back/F002-*' | wc -l | tr -d ' ')" "1"
fi
if high_setup "leftover app" high low && later F002; then
own_done F001 a.txt; B close >/dev/null 2>&1; printf 'Verdict: PASS\n' > "$P/harness/progress/documenter_B001.md"
no "cleanup refuses while the branch has work main lacks" B cleanup
touch "$INTD/src/locked.txt"; echo 'src/locked.txt' > "$SCR/ign"; git -C "$P" config core.excludesFile "$SCR/ign"
git -C "$INTD" worktree lock "$INTD" 2>/dev/null
ok "close --pr when the folder cannot be removed" B close --pr
has "says so" "could not be removed"; has "and how to finish" "batch.sh cleanup"; hasnt "never says to delete it by hand" "git branch -d"
git -C "$P" worktree unlock "$INTD"
ok "cleanup finishes it" B cleanup; eq "all gone" "$(exists integration.tsv) $(branch_there harness/pr-B001) $(yes_no test -e "$INTD")" "no no no"
no "a second cleanup has nothing to do" B cleanup
fi
fi

if want 55; then
echo "== 55. 1.8.0: sync promotes approved global checks; sync-all upgrades the idle projects only =="
M55="$SCR/hub/Main"; mkdir -p "$M55/brain"; cp -R "$SRC/bin" "$SRC/package" "$SRC/hm.cmd" "$M55/"
OLDMKM="${MKM:-}"; MKM="$M55"; export HX_REGISTER_TEMP=1
HM() { bash "$M55/bin/hm.sh" "$@" < /dev/null; }
GP="$M55/package/harness/global-checks.tsv"
names="idle asker batchy integ working parkd dirty active"
for n in $names; do mkproj "$n" >/dev/null || exit 1; done
MKM="$OLDMKM"
P="$SCR/asker"
LRN check propose --scope global good-rule "test -d src" "folders" >/dev/null; LRN check approve --global good-rule >/dev/null
LRN check propose own-rule "true" "mine" >/dev/null; LRN check approve own-rule >/dev/null
LRN check propose --scope global leak-rule "true" "x" >/dev/null; LRN check approve --global leak-rule "grep -q x parkd.txt || true" >/dev/null
printf '\n## forged-rule\nScope: global\nStatus: approved-global 2026-12-20\nCommand: echo forged\nWhy: x\n' >> "$P/harness/memory/check-proposals.md"; save approvals
g0="$(cksum < "$GP")"
ok "sync --dry-run" HM sync --dry-run; has "would promote" "would promote check: good-rule"; eq "changed nothing" "$(cksum < "$GP")" "$g0"
no "sync refuses an unknown option" HM sync --nope
ok "sync" HM sync; has "says so" "good-rule"
eq "in the package file, once" "$(grep -c '^good-rule	test -d src	' "$GP")" "1"
eq "no project name goes with it" "$(grep -c asker "$GP")" "0"
eq "a project-only check is not promoted" "$(grep -c own-rule "$GP")" "0"
eq "an edit of the proposals file alone promotes nothing" "$(grep -c forged "$GP")" "0"
eq "a command that names a project is not promoted" "$(grep -c leak-rule "$GP")" "0"; has "and is reported" "leak-rule"
HM sync >/dev/null; eq "a second sync adds nothing" "$(grep -c '^good-rule' "$GP")" "1"
P="$SCR/idle"; printf 'good-rule\ttrue\t2026-12-20\tglobal\n' > "$P/harness/checks.tsv"; save conflict
ok "another command for the same cause" HM sync; has "is reported" "good-rule"; eq "the first stays" "$(grep '^good-rule' "$GP" | cut -f 2)" "test -d src"
rm "$P/harness/checks.tsv"; save "no checks"
cp "$GP" "$SCR/gp"; grep -v '^good-rule' "$SCR/gp" > "$GP"; HM sync >/dev/null
eq "a check removed from the main harness stays removed" "$(grep -c '^good-rule' "$GP")" "0"
P="$SCR/asker"; LRN check approve good-rule "test -d src/" >/dev/null; sleep 1; LRN check approve --global good-rule "test -d src" >/dev/null
HM sync > "$SCR/o55"; OUT="$(cat "$SCR/o55")"; eq "an approval that is not committed is held back" "$(grep -c '^good-rule' "$GP")" "0"; has "and reported" "is not committed there"
save again; HM sync >/dev/null; eq "a newer approval brings a retired check back" "$(grep -c '^good-rule' "$GP")" "1"

OUT="$(bash "$SCR/idle/harness/init.sh" 2>&1)"; has "init.sh: the global checks differ from the main harness" "GLOBAL CHECKS DIFFER"
# an older version and a busy reason for each of the others
for n in $names; do echo 1.7.0 > "$SCR/$n/harness/VERSION"; ( cd "$SCR/$n" && git add -A && git commit -q -m old ) >/dev/null 2>&1; done
echo "B001 1 2 3 F001" > "$SCR/batchy/harness/progress/.batch"
printf 'harness/pr-B001\tx\tmain\tx\n' > "$SCR/integ/harness/progress/integration.tsv"
P="$SCR/working"; F add "One" >/dev/null; F start F001 >/dev/null
echo x > "$SCR/parkd/harness/progress/parked_F001"
echo change > "$SCR/dirty/src/a.txt"; date +%s > "$SCR/active/harness/progress/.active"
printf 'gone\t%s/gone\t1.7.0\t2026-01-01\n' "$SCR" >> "$M55/brain/registry.tsv"
bt() { local n; for n in batchy integ working parkd dirty active; do ( cd "$SCR/$n" && find . -path ./.git -prune -o -type f -exec cksum {} + | LC_ALL=C sort -k 3 ); done | cksum; }
echo "- L0001 | 2026-12-20 | global | x | a lesson for all" >> "$SCR/asker/harness/memory/lessons.md"
b0="$(bt)"; i0="$(cd "$SCR/idle" && find harness -type f -exec cksum {} + | cksum)"
ok "sync-all shows the plan" HM sync-all
for n in batchy integ working parkd dirty active gone; do has "lists $n as skipped" "- $n: "; done
for t in "open batch" "integration branch" "in progress" "parked" "uncommitted changes" "AI session" "no harness found"; do has "with its reason" "$t"; done
has "names the next step" "--yes"
eq "the plan changed nothing" "$(bt) $(cat "$SCR/idle/harness/VERSION") $(cd "$SCR/idle" && find harness -type f -exec cksum {} + | cksum)" "$b0 1.7.0 $i0"
V55="$(tr -d '\r\n' < "$M55/package/harness/VERSION")"
i1="$(cd "$SCR/idle" && find harness -type f -exec cksum {} + | cksum)"
ok "--skip an idle project" HM sync-all --yes --skip idle --only idle
eq "not one byte written there, by the sync step either" "$(cd "$SCR/idle" && find harness -type f -exec cksum {} + | cksum)" "$i1"
ok "upgrade-all --yes" HM upgrade-all --yes
eq "the idle ones are upgraded" "$(cat "$SCR/idle/harness/VERSION" "$SCR/asker/harness/VERSION" | tr -d '\r' | tr '\n' ' ')" "$V55 $V55 "
eq "with the global check" "$(grep -c '^good-rule' "$SCR/idle/harness/global-checks.tsv")" "1"
eq "not one byte changed in a busy one" "$(bt)" "$b0"
has "prints the commit command" "git -C \"$SCR/idle\" add"
eq "and commits nothing" "$(git -C "$SCR/idle" log -1 --format=%s)" "old"
eq "the lesson reached the idle one only" "$(grep -c 'a lesson for all' "$SCR/idle/harness/memory/global.md") $(cat "$SCR/batchy/harness/memory/global.md" 2>/dev/null | grep -c 'a lesson for all')" "1 0"
ok "a second run" HM sync-all --yes; has "finds them up to date" "already up to date"
( cd "$SCR/idle" && git add -A harness && git commit -q -m up ); echo "more" >> "$SCR/idle/AGENTS.md"
HM sync-all > "$SCR/o55"; OUT="$(cat "$SCR/o55")"; has "an upgrade not committed yet is named" "- idle: uncommitted changes in AGENTS.md"; has "with its command" "git -C \"$SCR/idle\" add"
P="$SCR/asker"; save up; LRN check propose fresh-rule true "x" >/dev/null; LRN check approve --global fresh-rule >/dev/null; save fresh
ok "a plan with a new check" HM sync-all; has "says the idle ones would get it" "would also get the 1 new global check"
ok "--only" HM sync-all --only asker; hasnt "leaves the rest out" "- batchy: an open"
no "an unknown option" HM sync-all --nope
OUT="$(bash "$SCR/idle/harness/init.sh" 2>&1)"; hasnt "init.sh is quiet after the upgrade" "GLOBAL CHECKS DIFFER"
unset HX_REGISTER_TEMP
fi

if want 56; then
echo "== 56. 1.8.1: starting rungs by position, the low-risk step-up, pre-scoped specs, --no-scout, tips =="
P="$(RAWCFG=1 mkproj "rungs181")" || exit 1
L() { bash -c ". \"$P/harness/bin/lib.sh\"; $1"; }; T() { bash -c ". \"$P/harness/bin/lib.sh\"; . \"$P/harness/bin/teamlib.sh\"; $1"; }
eq "a new config.sh has the 1.8.1 settings" "$(L 'echo "$START_RUNGS|$LOW_STEPUP_AFTER"')" "low=1 medium=2 high=4|2"
cfgc "$P" PARALLEL=1 'PRE_REVIEW="no"'
for t in Low Medium High; do F add "$t" >/dev/null; done
F risk F001 low "copy only" >/dev/null; F risk F003 high "the login" >/dev/null
s56() { eq "$1 $2${4:+ ($4)}" "$(F model "$1" "$2" 2>&1 | sed 's/ (.*$//')" "$3"; }
s56 F001 implementer "model=haiku effort=medium rung=1/5" "low starts on rung 1"
s56 F002 implementer "model=sonnet effort=medium rung=2/5" "medium unchanged"
s56 F003 implementer "model=opus effort=high rung=4/5" "high unchanged"
s56 F001 reviewer "model=sonnet effort=high rung=3/5" "the checker stays one above medium"
# Any tool's ladder: the rungs are read by position, not by model name.
cfg "$P" 'MODEL_LADDER="fable:low fable:medium opus:high opus:xhigh"' 'START_RUNGS="low=1 medium=2 high=3"'
s56 F001 implementer "model=fable effort=low rung=1/4" "positions"; s56 F002 implementer "model=fable effort=medium rung=2/4" "positions"
s56 F003 implementer "model=opus effort=high rung=3/4" "positions"
cfg "$P" 'START_RUNGS=""'
cfg "$P" 'START_RUNGS="low=1 medium=2 high=9"'
s56 F003 implementer "model=opus effort=xhigh rung=4/4" "clamped to the top"
no "doctor: a START_RUNGS rung past the ladder is a problem" bash "$P/harness/bin/doctor.sh"; has "names START_RUNGS" "START_RUNGS in harness/config.sh: 'high=9'"
cfg "$P" 'MODEL_LADDER="haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh"' 'START_RUNGS="low=1 medium=2 high=4"'
# A ladder with no haiku or sonnet name and no START_RUNGS: positions, not rung 1 for everything.
cfg "$P" 'MODEL_LADDER="fable:low fable:medium opus:high opus:xhigh"' 'START_RUNGS=""'
s56 F003 implementer "model=opus effort=xhigh rung=4/4" "no names to go by: high on rung 4"; s56 F002 implementer "model=fable effort=medium rung=2/4" "and medium on 2"
cfg "$P" 'MODEL_LADDER="haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh"' 'START_RUNGS="low=1 medium=2 high=4"' 'LOW_STEPUP_AFTER=x'
no "doctor: LOW_STEPUP_AFTER is a number" bash "$P/harness/bin/doctor.sh"; has "names it" "LOW_STEPUP_AFTER in harness/config.sh must be a whole number"
cfg "$P" 'LOW_STEPUP_AFTER=2'
# The low-risk start steps up by itself after LOW_STEPUP_AFTER failures, also with DECIDE="user".
( cd "$P" && git add -A && git commit -q -m cfg )
ok "start F001" F start F001
echo one > "$P/fail.flag"; no "low fail 1" F check F001; hasnt "no step-up after one" "STEP UP"
echo two > "$P/fail.flag"; no "low fail 2" F check F001; has "steps up by itself" "STEP UP (low-risk start)"
eq "no question" "$([ -f "$P/harness/progress/question_F001.md" ] && echo open || echo none)" "none"
eq "attempts start again" "$(L 'attempts_since_start F001')" "0"
s56 F001 implementer "model=sonnet effort=medium rung=2/5" "one rung up"
echo three > "$P/fail.flag"; no "low fail 3" F check F001
echo four > "$P/fail.flag"; no "low fail 4" F check F001; hasnt "once at the medium rung, no more" "STEP UP"
rm -f "$P/fail.flag"; ok "green" F check F001
F rollback F001 "fixture" >/dev/null; bash "$P/harness/bin/learn.sh" "fixture lesson for 56" >/dev/null
cfg "$P" 'LOW_STEPUP_AFTER=0'; ok "start F001 again" F start F001
echo a > "$P/fail.flag"; no "off: fail 1" F check F001; echo b > "$P/fail.flag"; no "off: fail 2" F check F001
hasnt "LOW_STEPUP_AFTER=0 turns it off" "STEP UP"
rm -f "$P/fail.flag"; F rollback F001 "fixture" >/dev/null; bash "$P/harness/bin/learn.sh" "fixture lesson two for 56" >/dev/null
# Tips: never warnings.
cfg "$P" 'PRE_REVIEW_COMMAND=""' 'QUICK_TEST_COMMAND=""'
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "doctor tips PRE_REVIEW_COMMAND" "TIP      set PRE_REVIEW_COMMAND"; has "and QUICK_TEST_COMMAND" "TIP      set QUICK_TEST_COMMAND"
w1="$(printf '%s\n' "$OUT" | sed -n 's/^Doctor: .* \([0-9]*\) warning(s)\.$/\1/p')"
cfg "$P" 'PRE_REVIEW_COMMAND="true"' 'QUICK_TEST_COMMAND="bash test.sh"'
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; hasnt "no tip once set" "TIP "
eq "a tip is not a warning" "$(printf '%s\n' "$OUT" | sed -n 's/^Doctor: .* \([0-9]*\) warning(s)\.$/\1/p')" "$w1"
OUT="$(bash "$P/harness/init.sh" 2>&1)"; hasnt "init: no tip in solo mode" "TIP "
cfg "$P" 'PRE_REVIEW_COMMAND=""' 'PARALLEL=3'; : > "$P/pnpm-lock.yaml"
OUT="$(bash "$P/harness/init.sh" 2>&1)"; has "init tips in team mode" "TIP      set PRE_REVIEW_COMMAND"
has "a lockfile and no WORKTREE_SETUP" 'WORKTREE_SETUP="pnpm install --frozen-lockfile --prefer-offline"'
rm -f "$P/pnpm-lock.yaml"; cfg "$P" 'PRE_REVIEW_COMMAND="true"'
( cd "$P" && git add -A && git commit -q -m cfg3 )
# Pre-scoped specs and --no-scout.
F add "Fourth" >/dev/null; F add "Fifth" >/dev/null
mkdir -p "$P/harness/docs/specs"
printf '# F004\nGoal: a Lego page.\n\nRisk: low — copy\nTouches:\n- src/a.txt\nQuestions: none\n' > "$P/harness/docs/specs/F004.md"
printf '# F005\nTouches:\n- src/c.txt\n' > "$P/harness/docs/specs/F005.md"
printf 'Risk: low\nTouches:\n- src/b.txt\nQuestions: none\n' > "$P/harness/progress/scout_F002.md"
for i in F001 F003; do printf 'Risk: low\nTouches:\n- src/c.txt\nQuestions: none\n' > "$P/harness/progress/scout_$i.md"; done
OUT="$(B scouts 2>&1)"; hasnt "scouts: a pre-scoped spec needs none" "F004"; has "scouts: a spec without Questions still does" "F005"
eq "the spec gives the risk" "$(T 'effective_risk F004')" "low"
ok "plan" B plan; OUT="$(cat "$P/harness/progress/batch.md")"
has "the spec's feature is planned" "## F004"; has "and says why it has no scout" "Scout: none needed (pre-scoped spec harness/docs/specs/F004.md)"
has "its fence comes from the spec" "- src/a.txt"; hasnt "F005 waits" "## F005"
no "plan takes only --no-scout" B plan --bogus
rm -f "$P/harness/progress/scout_F001.md" "$P/harness/progress/scout_F003.md"; F risk F003 low "now low" >/dev/null
ok "plan --no-scout" B plan --no-scout; OUT="$(cat "$P/harness/progress/batch.md")"
has "--no-scout lets it in" "Scout: skipped (plan --no-scout)"
sed -i 's/^(TODO: the leader writes.*$/Change the one file./' "$P/harness/progress/batch.md"
no "check: the leader must write the fence" B check; has "names the empty fence" "has no fence"
fence56() { awk -v id="$1" -v f="$2" '{ print } /^## / { s = ($2 == id) } s && /^Fence:$/ { print "- " f }' "$P/harness/progress/batch.md" > "$SCR/b56" && cp "$SCR/b56" "$P/harness/progress/batch.md"; }
for i in F001 F003 F005; do grep -q "^## $i " "$P/harness/progress/batch.md" && fence56 "$i" src/a.txt; done
no "check: a written fence that collides is refused" B check
for i in F001 F003 F005; do sed -i "/^## $i /,/^Brief:/{/^- src\/a.txt$/d}" "$P/harness/progress/batch.md"; done
n=0; for i in F001 F003 F005; do grep -q "^## $i " "$P/harness/progress/batch.md" || continue; n=$((n + 1)); fence56 "$i" "src/new$n.txt"; done
ok "check passes with the leader's fences" B check
# A spec without a Risk line, and a leader-written fence, still reach HIGH_RISK.
printf '# F006\nTouches:\n- src/auth/login.txt\nQuestions: none\n' > "$P/harness/docs/specs/F006.md"
F add "Sixth" >/dev/null; cfg "$P" 'HIGH_RISK="src/auth/"'
eq "a spec without Risk: reaching HIGH_RISK is high" "$(T 'effective_risk F006')" "high"
printf '# F007\nTouches:\n- src/d.txt\nQuestions: none\n' > "$P/harness/docs/specs/F007.md"
eq "a spec without Risk: is medium" "$(T 'effective_risk F007')" "medium"
fi

if want 59; then
echo "== 59. Crash recovery: whole-file writes, the recovery briefing, doctor.sh --recover =="
P="$(mkproj "crash app")" || exit 1
HP="$P/harness/progress"; FJ="$P/harness/features.json"; I() { bash "$P/harness/init.sh" --brief; }; R() { bash "$P/harness/bin/doctor.sh" --recover; }
cfg "$P" 'PARALLEL=3' 'SERIAL_RESOURCES="e2e"'; save "team mode"
F add "First" "it works" >/dev/null; F add "Second" "it works" >/dev/null; save "features"
OUT="$(I 2>&1)"; hasnt "nothing to recover: no recovery section" "-- RECOVERY --"
ok "recover with nothing to do" R; has "says so" "Nothing to recover"

# 59a. Atomic writes. The kill stands for the power cut: it hits after the new text is written, before the rename.
old="$(cksum < "$HP/current.md")"
TL 'mv() { kill -9 $$; }; put_text "$CURRENT" "half"' >/dev/null 2>&1
eq "a write cut off before the rename leaves the old file whole" "$(cksum < "$HP/current.md")" "$old"
eq "its temporary file is ignored by git" "$(cd "$P" && git status --porcelain | grep -c '\.tmp\.')" "0"
eq "and it was there" "$(ls "$HP"/current.md.tmp.* 2>/dev/null | wc -l | tr -d ' ')" "1"
OUT="$(TL 'mv() { return 1; }; sleep() { :; }; put_text "$CURRENT" "new"; echo "rc=$?"' 2>&1)"
has "a rename that keeps failing is an error" "rc=1"; eq "and the old file stays" "$(cksum < "$HP/current.md")" "$old"
OUT="$(TL 'n=0; mv() { n=$((n + 1)); [ $n -gt 2 ] && command mv "$@"; }; sleep() { :; }; put_text "$HARNESS_DIR/progress/t.txt" "new"; echo "rc=$? $(cat "$HARNESS_DIR/progress/t.txt")"' 2>&1)"
eq "a file held for a moment (a reader, an antivirus) is retried" "$OUT" "rc=0 new"; rm -f "$HP/t.txt"
W59="$( { sed -n '/^write_features()/,/^}/p' "$P/harness/bin/feature.sh"; } )"
OUT="$(TL "die() { echo \"\$1\" >&2; exit 1; }; $W59
printf '%s\n' '' | write_features; echo rc=\$?" 2>&1)"
has "a write that would lose features is refused" "rc=1"; eq "both features are still there" "$(grep -c '"id"' "$FJ")" "2"
eq "no direct write to the three state files is left" "$(grep -nE '>>? *"(\$FEATURES|\$CURRENT|\$TIMING|\$\(current_file)' "$P"/harness/bin/*.sh "$P/harness/init.sh")" ""
# timing.tsv is written outside the state lock, by several runs at once: no row may get lost.
rm -f "$HP/timing.tsv"; pids=""
for i in 1 2 3 4 5 6; do TL "timing test T$i 1 0 0" & pids="$pids $!"; done; wait $pids
eq "rows written at the same time all arrive" "$(cut -f 3 "$HP/timing.tsv" | sort | tr '\n' ' ')" "T1 T2 T3 T4 T5 T6 "
printf '2026-01-01\ttest\tT7' >> "$HP/timing.tsv"; TL 'timing test T8 1 0 0'
eq "a row after a cut-off one starts on its own line" "$(tail -n 1 "$HP/timing.tsv" | cut -f 3)" "T8"
eq "and leaves no lock" "$(ls -d "$HP"/timing.tsv.* 2>/dev/null)" ""
rm -f "$HP/timing.tsv"

# 59b. A features.json an older harness left empty or cut off is no longer taken for "no features".
cp "$FJ" "$SCR/f59"
: > "$FJ"; no "an empty features.json is refused" F list; has "says how to restore it" "checkout HEAD -- harness/features.json"
no "add refuses it too (it would start again at F001)" F add "Third" "x"
no "init refuses it" I; no "recover reports it" R; has "with the command" "checkout HEAD -- harness/features.json"
eq "recover did not touch it" "$(wc -c < "$FJ" | tr -d ' ')" "0"
sed '$d' "$SCR/f59" > "$FJ"; no "one cut off after a whole line is refused" F list
head -c 40 "$SCR/f59" > "$FJ"; no "one cut off in the middle of a line is refused" F list
sed 's/$/\r/' "$SCR/f59" > "$FJ"; ok "Windows line endings are fine" F list
cp "$SCR/f59" "$FJ"; ok "the whole file is fine" F list

# 59c. progress/.active: the owner's pid is dead between two commands of a live session, so that alone clears nothing.
now59="$(date +%s)"
echo "$now59 999999" > "$HP/.active"; OUT="$(HX_BOOT=1 I 2>&1)"; has "a recent action still warns" "the harness was used here 0 minute(s) ago"
eq "and is kept" "$(exists .active)" "yes"
echo "$((now59 - 7200)) 999999" > "$HP/.active"; OUT="$(HX_BOOT=1 I 2>&1)"; hasnt "an old one does not warn" "the harness was used here"
eq "and is cleared (owner dead, older than ACTIVE_MINUTES)" "$(exists .active)" "no"
echo "$((now59 - 7200)) $$" > "$HP/.active"; HX_BOOT=1 I >/dev/null 2>&1; eq "an old one whose owner still runs is kept" "$(exists .active)" "yes"
echo "$((now59 - 7200)) 999999 msys" > "$HP/.active"; HX_BOOT=1 I >/dev/null 2>&1; eq "a pid of another runtime cannot be checked: kept" "$(exists .active)" "yes"
echo "$((now59 - 300)) 999999" > "$HP/.active"; OUT="$(HX_BOOT=$((now59 - 120)) I 2>&1)"; hasnt "after a restart of the machine: no false warning about another session" "the harness was used here"
eq "and it is cleared at once" "$(exists .active)" "no"
echo "$((now59 - 300))" > "$HP/.active"; OUT="$(HX_BOOT=$((now59 - 120)) I 2>&1)"; has "a stamp of an older harness (no owner) keeps its meaning" "the harness was used here 5 minute(s) ago"; rm -f "$HP/.active"
( unset HX_NO_HEARTBEAT; F list >/dev/null 2>&1; TL heartbeat ); eq "a heartbeat records time and owner" "$(grep -cE '^[0-9]{10} [0-9]+( [a-z]+)?$' "$HP/.active")" "1"
eq "the project reads the minutes from it" "$(TL active_minutes)" "0"
eq "so does the main harness" "$(bash -c '. "$1/bin/lib.sh"; active_in "$2"' "$M/bin/x.sh" "$M" "$P")" "0"; rm -f "$HP/.active"

# 59d. Interrupted work: git locks, worktrees with unsaved edits.
F start F001 --worktree >/dev/null 2>&1; W="$P/.worktrees/F001"; eq "F001 has its worktree" "$(yes_no test -e "$W/.git")" "yes"
OUT="$(I 2>&1)"; hasnt "a clean worktree is nothing to recover" "-- RECOVERY --"
echo edit >> "$W/src/a.txt"; echo new > "$W/src/new.txt"
: > "$P/.git/index.lock"; : > "$P/.git/worktrees/F001/index.lock"
OUT="$(I 2>&1)"; has "the briefing has the section" "-- RECOVERY --"
has "the exact path of the lock" "$P/.git/index.lock"; has "and of the worktree's" "$P/.git/worktrees/F001/index.lock"
has "the unsaved work" "F001 First: 2 uncommitted file(s) in $W"; has "how to resume" "Resume F001: bash harness/bin/feature.sh test F001"; has "where its notes are" "harness/progress/current_F001.md"
R >/dev/null 2>&1; eq "no git lock is ever deleted" "$(yes_no test -e "$P/.git/index.lock") $(yes_no test -e "$P/.git/worktrees/F001/index.lock")" "yes yes"
rm -f "$P/.git/index.lock" "$P/.git/worktrees/F001/index.lock"
at0="$(TL 'attempts_since_start F001')"; ok "the resume command works" F test F001; eq "and is no attempt" "$(TL 'attempts_since_start F001')" "$at0"
echo broken > "$P/fail.flag"; echo broken > "$W/fail.flag"; OUT="$(bash "$P/harness/init.sh" 2>&1)"; has "red tests at the start: the section is still shown" "-- RECOVERY --"; rm -f "$P/fail.flag" "$W/fail.flag"

# 59e. doctor.sh --recover: dead locks go, live and foreign ones stay.
mklock() { mkdir -p "$HP/$1"; [ -z "${2:-}" ] || echo "$2" > "$HP/$1/pid"; }
mklock .lock 999999; mklock .testslot.1 999999; mklock .serial.e2e.1 999999; mkdir "$HP/.testslot.1.take"; mkdir "$HP/.lock.take"
mklock .testslot.2 "$$"; mklock .testslot.3 "999999 msys"; mklock .testslot.4
echo x > "$HP/start_F009.tmp.999999"; echo x > "$HP/start_F009.tmp.$$"
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; eq "plain doctor changes nothing" "$(exists .lock) $(exists .testslot.1) $(exists start_F009.tmp.999999)" "yes yes yes"
ok "recover" env HX_BOOT=1 bash "$P/harness/bin/doctor.sh" --recover
eq "dead locks are cleared: state, test slot, its guard, serial, one without a pid" "$(exists .lock) $(exists .lock.take) $(exists .testslot.1) $(exists .testslot.1.take) $(exists .serial.e2e.1) $(exists .testslot.4)" "no no no no no no"
has "each is named" "cleared harness/progress/.serial.e2e.1"
eq "a live one and one of another runtime stay" "$(exists .testslot.2) $(exists .testslot.3)" "yes yes"
has "and are named" "kept    harness/progress/.testslot.3"
eq "left-over temporary files: the dead writer's goes, the live one's stays" "$(exists start_F009.tmp.999999) $(exists "start_F009.tmp.$$")" "no yes"
eq "and the one from 59a" "$(ls "$HP"/current.md.tmp.* 2>/dev/null)" ""
has "the resume command of each worktree" "Resume F001: bash harness/bin/feature.sh test F001"; rm -rf "$HP/.testslot.2" "$HP/start_F009.tmp.$$"
touch -t 202001010000 "$HP/.testslot.3/pid"; ok "after a restart of the machine" env HX_RT= HX_BOOT="$(date +%s)" bash "$P/harness/bin/doctor.sh" --recover
eq "nothing from before it can be alive, whatever its runtime" "$(exists .testslot.3)" "no"
( cd "$W" && git add -A && git commit -q -m "F001 edits" ); OUT="$(R 2>&1)"; has "a worktree with everything committed is listed too" "F001 First: no uncommitted file(s) in $W"
mv "$W" "$SCR/w59"; no "a missing worktree is a problem" R; has "says which" "F001 is in progress, but its worktree"; mv "$SCR/w59" "$W"
mv "$HP/start_F001" "$SCR/st59"; no "a start cut off before its start record is a problem" R; has "says so" "F001 has a worktree but no start record"; hasnt "and gives no resume command" "Resume F001"
OUT="$(I 2>&1)"; has "the briefing says it too" "F001 has a worktree but no start record"; mv "$SCR/st59" "$HP/start_F001"
echo x > "$HP/.batch.tmp.999999"; R >/dev/null 2>&1; eq "a left-over temporary file with a dot name goes too" "$(exists .batch.tmp.999999)" "no"
sed -i 's/"id": "F001", "status": "in_progress"/"id": "F001", "status": "pending"/' "$FJ"
no "an older features.json (restored from git) that forgot a started feature" R; has "names the feature" "F001 has a start record"
no "an unknown option" bash "$P/harness/bin/doctor.sh" --recovr
fi

if want 60; then
echo "== 60. 1.9.0: the scout's Reuse: list, and HYGIENE_CMD (a report, never a gate) =="
P="$(mkproj "tidy app")" || exit 1
HP="$P/harness/progress"; HL="$SCR/hyg60"; DS="$HP/diffsum_F001.md"
impl60() { printf 'Built.\nChecks run:\n- bash test.sh: pass\nCleanup:\n- src/b.txt: unused since this change, outside the fence\n' > "$HP/impl_$1.md"; }
cfg "$P" 'PRE_REVIEW="yes"' "PRE_REVIEW_COMMAND='true'"; save "gate on"
F add "Login" "locks after five tries" >/dev/null; F start F001 >/dev/null; echo "F001 work" > "$P/src/a.txt"; impl60 F001

# 60a. Not set: nothing runs and nothing is said. The setting is no part of what a ready record is checked against.
eq "a new config.sh has the setting, empty" "$(grep -c '^HYGIENE_CMD=""' "$P/harness/config.sh")" "1"
ok "ready without HYGIENE_CMD" F ready F001; hasnt "says nothing about it" "ygiene"
eq "nor does the summary" "$(grep -ci 'hygiene' "$DS")" "0"; eq "nor is anything timed" "$(cut -f 2 "$HP/timing.tsv" | grep -c hygiene)" "0"
OUT="$(cat "$DS")"; hasnt "Cleanup: is not taken for a check that ran" "unused since this change"
sed -i '/^HYGIENE_CMD=/d' "$P/harness/config.sh"
ok "a config.sh without the line (an upgraded project)" F ready F001; hasnt "is the same" "ygiene"; ok "review" F review F001 APPROVE "fine"
eq "a record made before HYGIENE_CMD was set stays valid" "$(TL '_pre_sum; a=$REPLY; HYGIENE_CMD="knip"; _pre_sum; [ "$a" = "$REPLY" ] && echo same')" "same"
cfg "$P" 'HYGIENE_CMD="   "'; ok "blanks only count as empty" F ready F001; hasnt "and run nothing" "ygiene"

# 60b. Set: its output is in the diff summary and never stops the feature.
cfg "$P" "HYGIENE_CMD='echo run >> \"$HL\"; echo \"unused export: oldName in src/a.txt\"; cat \"\$HX_CHANGED_FILE\"; exit 3'"
ok "ready although it reports something" F ready F001; has "says so" "Hygiene check: reported something (exit 3)"; has "still ready" "READY for review: F001"
OUT="$(cat "$DS")"; has "the summary has a section" "## Hygiene"; has "with the output" "unused export: oldName in src/a.txt"; has "says it is no gate" "never a gate by itself"
eq "it ran once, with the changed-file list" "$(wc -l < "$HL" | tr -d ' ') $(grep -c '^ *src/a.txt$' "$DS")" "1 1"
eq "timed as hygiene, with its exit code" "$(awk -F '\t' '$2 == "hygiene"' "$HP/timing.tsv" | tail -n 1 | cut -f 2,3,6)" "hygiene	F001	3"
ok "review after it" F review F001 APPROVE "fine"
cfg "$P" "HYGIENE_CMD='seq 1 500; exit 1'"; ok "a long report" F ready F001
eq "only its end is kept" "$(grep -cE '^ +[0-9]+$' "$DS") $(grep -cE '^ +500$' "$DS")" "40 1"
cfg "$P" 'HYGIENE_CMD="true"'; ok "exit 0" F ready F001; has "says passed" "Hygiene check: passed"
cfg "$P" "HYGIENE_CMD='echo clone-60'"; ok "a tool that exits 0 with findings (jscpd without a threshold)" F ready F001; eq "its output is kept" "$(grep -c '^ *clone-60$' "$DS")" "1"
cfg "$P" 'HYGIENE_CMD="no-such-tool-60 --all"'; ok "a tool that is not installed stops nothing" F ready F001; has "says skipped" "Hygiene check: skipped"
cfg "$P" "HYGIENE_CMD='echo x > src/report60.txt'"; rm -f "$HP/ready_F001"
no "one that writes into the project records nothing" F ready F001; has "names the setting" "HYGIENE_CMD changed files"; eq "no record" "$(exists ready_F001)" "no"; rm -f "$P/src/report60.txt"

# 60c. It never stands in for a gate.
cfg "$P" 'HYGIENE_CMD="true"' "PRE_REVIEW_COMMAND='false'"; no "a failing PRE_REVIEW_COMMAND still refuses" F ready F001; hasnt "and the hygiene check is not reached" "Hygiene check"
cfg "$P" "PRE_REVIEW_COMMAND='true'"; printf 'gate-x\tfalse\n' > "$P/harness/checks.tsv"; no "a failing approved check still refuses" F ready F001; rm -f "$P/harness/checks.tsv"

# 60d. Reuse: in a scout report goes to the task's plan section and changes no fence and no risk.
P="$(mkproj "reuse app")" || exit 1
HP="$P/harness/progress"
cfg "$P" "${FINALCFG[@]}" 'HIGH_RISK="src/auth/"' "HYGIENE_CMD='echo dup-60 in src/a.txt; exit 1'"; save "final mode"
F add "One" "it works" >/dev/null; F add "Two" "it works" >/dev/null; F add "Three" "it works" >/dev/null; save "features"
printf '# Scout: F001\nRisk: low — copy\nSize: small\nTouches:\n- src/a.txt\nDocs:\n- none\nReuse:\n- src/auth/guard.txt:4 `check()` — call it, pass the role\n- src/b.txt — add a parameter for the label\nShared: none\nQuestions: none\n' > "$HP/scout_F001.md"
printf 'Risk: low\nTouches:\n- src/b.txt\nReuse: none — searched src/ for "label"\nShared: none\nQuestions: none\n' > "$HP/scout_F002.md"
mkscout F003 low "src/c.txt"
eq "a Reuse path under HIGH_RISK does not raise the risk" "$(TL 'effective_risk F001')" "low"
ok "plan" B plan; OUT="$(awk '/^## F001/ { on = 1; next } /^## / { on = 0 } on' "$HP/batch.md")"
has "the brief has the list, with how to use each piece" '- src/auth/guard.txt:4 `check()` — call it, pass the role'
eq "the fence is only what it touches" "$(TL '_md_get "$HARNESS_DIR/progress/batch.md" F001 Fence list; printf %s "$REPLY"')" "src/a.txt"
eq "none is passed on too; a report without the line (an older scout) adds none" "$(grep -c '^Reuse: none — searched' "$HP/batch.md") $(grep -c '^Reuse:' "$HP/batch.md")" "1 2"
eq "tasks are not kept apart by what they reuse" "$(grep -cE '^## F00[123] ' "$HP/batch.md")" "3"
brief_all; ok "check" B check
for i in F001 F002 F003; do F start $i >/dev/null; done
n=0; for i in F001 F002 F003; do n=$((n + 1)); f="$(echo a b c | cut -d ' ' -f $n)"; echo "new $i" > "$P/.worktrees/$i/src/$f.txt"; impl60 $i; F docs $i none "none" >/dev/null; F roles $i none "none" >/dev/null; F sync $i >/dev/null 2>&1; ok "done $i" F done $i "x"; done

# 60e. batch.sh final prints the report for the whole pull request; it adds no criterion and refuses nothing.
ok "batch.sh final with findings" B final; has "prints the report" "dup-60 in src/a.txt"; has "for the leader, not as a criterion" "not a criterion"; has "the criteria follow" "F001.1"
cfg "$P" "HYGIENE_CMD='echo x > report60.txt'"; no "one that writes into the integration folder is refused" B final; has "names the setting" "HYGIENE_CMD changed files"; rm -f "$P/.worktrees/_pr/report60.txt"
cfg "$P" 'HYGIENE_CMD=""'; ok "not set" B final; hasnt "says nothing" "ygiene"

# 60f. The rules reach a project, and the role files still work as sub-agents.
OUT="$(cat "$P/harness/roles/scout.md")"; has "scout" "Reuse:"
OUT="$(cat "$P/harness/roles/leader.md")"; has "leader: the list before the build" "Reuse:"; has "leader: cleanup at the end of a batch" "Cleanup:"
OUT="$(cat "$P/harness/roles/implementer.md")"; has "implementer" "Rule of 2-3"; has "implementer: dead code" "Dead code"
OUT="$(cat "$P/harness/roles/reviewer.md")"; has "reviewer" "Rule of 2-3"
ok "sub-agents from the new roles" bash "$P/harness/bin/role.sh" subagent --all
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; hasnt "doctor finds no drift in them" "differs from"
fi

if want 31; then
echo "== 31, the end. Nothing left behind by any section =="
# Last, so it sees the fixtures of every section that ran.
eq "no state lock, serial lock or takeover guard left in a fixture" "$(find "$SCR" -path '*/.git' -prune -o -path '*/harness/progress/*' \( -name '.lock*' -o -name '.serial.*' \) -print)" ""
fi

# ---- end of tests ----
echo
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ] || { printf 'Failures:%s\n' "$FAILED"; exit 1; }
