#!/usr/bin/env bash
# tests/windows.sh — only the Windows-specific checks, for Git Bash on Windows.
#   bash tests/windows.sh <scratch-folder>
# Everything else is covered by tests/team-mode.sh, which runs much faster in WSL or on Linux/macOS.
# This file installs ONE project (process starts are slow on Windows) and checks what only Windows has:
# paths with spaces and "&", cygpath (Windows paths in output and JSON), PowerShell reading
# status --json, the .cmd wrappers run from cmd.exe (arguments with spaces), CRLF config files, and a
# clone made with core.autocrlf=true; install-main with Windows paths; 1.7.0: the scripts in WSL with the commands in Git Bash, and
# the Git Bash route (HX_WSL=0). Exit 0 = every check passed; it prints the time of each step.
set -u
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCR="${1:-}"; [ -n "$SCR" ] || { echo "usage: bash tests/windows.sh <scratch-folder>" >&2; exit 2; }
command -v cygpath >/dev/null 2>&1 && command -v cmd.exe >/dev/null 2>&1 \
  || { echo "windows.sh: needs Git Bash on Windows (cygpath and cmd.exe). Use tests/team-mode.sh elsewhere." >&2; exit 2; }
rm -rf "$SCR"; mkdir -p "$SCR"; SCR="$(cd "$SCR" && pwd)"

PASS=0; FAIL=0; FAILED=""; T0=$SECONDS; TS=$SECONDS
pass() { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); FAILED="$FAILED
  - $1"; echo "FAIL: $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | tail -n 12 | sed 's/^/      /'; }
ok() { local d="$1"; shift; OUT="$("$@" 2>&1)"; RC=$?; [ $RC -eq 0 ] && pass || fail "$d (exit $RC)" "$OUT"; }
has() { case "$OUT" in *"$2"*) pass;; *) fail "$1: output lacks '$2'" "$OUT";; esac; }
eq() { [ "$2" = "$3" ] && pass || fail "$1: got '$2', expected '$3'"; }
STEP=""
step() { [ -z "$STEP" ] || echo "   $STEP: $(( SECONDS - TS ))s"; STEP="$1"; TS=$SECONDS; [ "$1" = "done" ] || echo "== $1"; }

# A main harness copy and one project, both in folders with spaces (the project also with "&").
M="$SCR/Main Harness"; P="$SCR/My App & Co/proj"
mkdir -p "$M/brain" "$P"
cp -R "$SRC/bin" "$SRC/package" "$SRC/hm.cmd" "$M/"
printf 'echo ok\n' > "$P/test.sh"
( cd "$P" && git init -q -b main && git config core.autocrlf false && git add -A && git commit -q -m init ) || { echo "git init failed" >&2; exit 1; }
WP="$(cygpath -w "$P")"; WM="$(cygpath -w "$M")"; MP="$(cygpath -m "$P")"

step "1. Install into a path with spaces and &"
ok "install" bash "$M/bin/install.sh" "$P" --test-cmd "bash test.sh" --yes
has "the Kickoff names the Windows path (cygpath -w)" "cd \"$WP\""
( cd "$P" && git add -A && git commit -q -m install ) || fail "commit the install"
V="$(tr -d '\r\n' < "$SRC/package/harness/VERSION")"
OUT="$(cat "$M/brain/INDEX.md")"; has "the project index has the project's row" "| proj | \`$MP\` | unknown | $V |"

step "2. A CRLF config.sh"
C="$P/harness/config.sh"; sed 's/$/\r/' "$C" > "$SCR/crlf" && cp "$SCR/crlf" "$C"
bash "$P/harness/bin/status.sh" --json > "$SCR/status.json" 2>&1; eq "status --json with a CRLF config" "$?" "0"
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "1.8.1: doctor with a CRLF config shows the tips" "TIP      set PRE_REVIEW_COMMAND"
eq "1.8.1: START_RUNGS reads cleanly from a CRLF config" "$(printf '%s\n' "$OUT" | grep -c "START_RUNGS in harness")" "0"

step "3. PowerShell reads status --json"
OUT="$(powershell.exe -NoProfile -Command "\$j = Get-Content -Raw -LiteralPath '$(cygpath -w "$SCR/status.json")' | ConvertFrom-Json; Write-Output (\$j.path + '|' + \$j.harness_version + '|' + \$j.team.review_granularity + '|' + \$j.team.tests_at_once)" 2>&1 | tr -d '\r')"
eq "JSON: native path, version, CRLF values without a carriage return" "${OUT//\\//}" "$MP|$(tr -d '\r\n' < "$SRC/package/harness/VERSION")|final_check|3"

step "4. The .cmd wrappers from cmd.exe"
printf '@echo off\r\ncd /d "%s"\r\ncall harness\\init.cmd\r\nexit /b %%ERRORLEVEL%%\r\n' "$WP" > "$SCR/init.bat"
ok "harness\\init.cmd" cmd.exe //c "$(cygpath -w "$SCR/init.bat")"; has "init reports READY" "READY"
printf '@echo off\r\ncd /d "%s"\r\ncall harness\\hx.cmd feature add "Two words title" "it works, with a comma"\r\nexit /b %%ERRORLEVEL%%\r\n' "$WP" > "$SCR/hx.bat"
ok "harness\\hx.cmd with arguments that have spaces" cmd.exe //c "$(cygpath -w "$SCR/hx.bat")"
OUT="$(cat "$P/harness/features.json")"; has "the title arrived whole" '"Two words title"'; has "the criterion arrived whole" 'it works, with a comma'
printf '@echo off\r\ncall "%s\\hm.cmd" status\r\nexit /b %%ERRORLEVEL%%\r\n' "$WM" > "$SCR/hm.bat"
ok "hm.cmd status from a main harness path with spaces" cmd.exe //c "$(cygpath -w "$SCR/hm.bat")"
eq "status: one row for the project, with its version" "$(printf '%s\n' "$OUT" | grep -cE "^proj +$V ")" "1"
eq "status: one table" "$(printf '%s\n' "$OUT" | grep -c '^PROJECT ')" "1"

step "4b. The main harness reads every project, also those after one whose scripts run in WSL"
printf 'second\t%s/second\t%s\t2026-01-01\n' "$(cygpath -m "$SCR")" "$V" >> "$M/brain/registry.tsv"
bash -c '. "$1/bin/lib.sh"; write_index' "$M/bin/x.sh" "$M"
OUT="$(cat "$M/brain/INDEX.md")"; has "index: the first project" "| proj | "; has "index: the next project" "| second | "
OUT="$(bash "$M/bin/status.sh" 2>&1)"; has "status: the next project" "second "
OUT="$(bash "$M/bin/status.sh" --json 2>&1)"; has "status --json: the first project" '"name": "proj"'; has "status --json: the next project" '"name": "second"'
OUT="$(bash "$M/bin/scorecard.sh" 2>&1)"; has "scorecard: the first project" "== proj =="; has "scorecard: the next project" "== second =="

step "4d. 1.8.0: sync-all from cmd.exe, paths with spaces"
( cd "$P" && git add -A && git commit -q -m state ) >/dev/null 2>&1
printf 'win-rule\ttest -f test.sh\t2026-12-20\n' >> "$M/package/harness/global-checks.tsv"
sa() { printf '@echo off\r\ncall "%s\\hm.cmd" sync-all %s\r\nexit /b %%ERRORLEVEL%%\r\n' "$WM" "$1" > "$SCR/sa.bat"; OUT="$(cmd.exe //c "$(cygpath -w "$SCR/sa.bat")" < /dev/null 2>&1)"; RC=$?; }
date +%s > "$P/harness/progress/.active"; sa ""; has "a project in use is left alone" "- proj: an AI session"
rm -f "$P/harness/progress/.active"; sa ""; has "the plan names the file" "update  harness/global-checks.tsv"; has "and changes nothing" "Nothing was changed"
sa "--yes"; eq "sync-all --yes" "$RC" "0"; has "the commit command quotes the path" "git -C \"$MP\" add"
eq "the global check arrived" "$(grep -c '^win-rule' "$P/harness/global-checks.tsv")" "1"
OUT="$(bash "$P/harness/bin/doctor.sh" 2>&1)"; has "doctor lists it" "global automatic check 'win-rule'"; case "$OUT" in *"differs from the main harness"*) fail "the same copy reads as the same (WSL and Windows paths)" "$OUT";; *) pass;; esac

step "4c. install-main from cmd.exe, with Windows paths"
cp -R "$SRC/.claude" "$SRC/AGENTS.md" "$SRC/CLAUDE.md" "$SRC/INSTALL.md" "$SRC/.gitignore" "$SRC/.gitattributes" "$M/"
WS="$(cygpath -w "$SCR")"
im() { printf '@echo off\r\ncall "%s\\hm.cmd" install-main %s\r\nexit /b %%ERRORLEVEL%%\r\n' "$WM" "$1" > "$SCR/im.bat"; OUT="$(cmd.exe //c "$(cygpath -w "$SCR/im.bat")" < /dev/null 2>&1)"; RC=$?; }
im "\"$WS\\My App & Co\" --yes"; eq "a folder of projects is refused" "$RC" "1"; has "recommends its own folder" "$(cygpath -m "$SCR")/My App & Co/Harness"
im "\"$WS\\My App & Co\\Harness\" --yes"; eq "a new Main Orchestrator in a folder that did not exist" "$RC" "0"
has "the next step names the Windows path" "cd \"$WS\\My App & Co\\Harness\""
O="$SCR/My App & Co/Harness"; eq "its files are there and its brain is empty" "$([ -f "$O/package/harness/VERSION" ] && [ -f "$O/.claude/skills/harness/SKILL.md" ] && [ -d "$O/brain" ] && ls -A "$O/brain" | wc -l | tr -d ' ')" "0"
im "\"$WS\\my app & co\\harness\" --yes"; has "another letter case: the same one, up to date" "Nothing to change"
im "\"$WS\\MAIN HARNESS\" --yes"; eq "the source itself in another letter case is refused" "$RC" "1"

step "5. A clone with core.autocrlf=true"
( cd "$P" && git add -A && git commit -q -m feature ) >/dev/null 2>&1
K="$SCR/My App & Co/clone"; git -c core.autocrlf=true clone -q "$P" "$K" || fail "clone with autocrlf=true"
eq "no CR in any .sh after the checkout" "$(find "$K/harness" -name '*.sh' -exec cat {} + | tr -cd '\r' | wc -c | tr -d ' ')" "0"
eq "the .cmd wrappers have CRLF" "$(tr -cd '\r' < "$K/harness/hx.cmd" | wc -c | tr -d ' ' | sed 's/^0$/none/;s/^[1-9][0-9]*$/yes/')" "yes"
ok "the cloned harness runs" bash "$K/harness/bin/status.sh"

step "6. 1.7.0: the harness scripts run in WSL, the project's commands in Git Bash"
cd "$P" || exit 1
WSLST="$(cut -f1 "$P/harness/progress/.wsl_ok" 2>/dev/null)"
if [ "$WSLST" != "ok" ]; then
  echo "   WSL is not usable here ($(cut -f3 "$P/harness/progress/.wsl_ok" 2>/dev/null)): only the Git Bash route is checked"
else
  printf 'echo "tc=${MSYSTEM:-none}|${MSYS_NO_PATHCONV:-unset}|$(command -v git)|${HX_LANE:-}"; [ -z "${HX_RC:-}" ] || exit "$HX_RC"\n' > "$P/tc.sh"
  printf 'SERIAL_RESOURCES="e2e:2"\n' >> "$P/harness/config.sh"
  WID="$(bash harness/bin/feature.sh add "Wsl" "runs" 2>&1 | sed -n "s/^Added \(F[0-9]*\).*/\1/p")"
  HX_WSL=0 bash harness/bin/feature.sh start "$WID" >/dev/null 2>&1
  ok "a serial run through WSL" bash harness/bin/feature.sh serial "$WID" e2e -- bash tc.sh
  has "the command ran in Git Bash with the Windows git and the MSYS settings of a normal Git Bash" "tc=MINGW64|unset|/mingw64/bin/git|1"
  HX_RC=7 bash harness/bin/feature.sh serial "$WID" e2e -- bash tc.sh >/dev/null 2>&1; eq "its exit code comes back" "$?" "7"
  OUT="$(bash harness/bin/feature.sh serial "$WID" e2e -- bash -c 'echo "[$1][$2]"' x "" "a b & c" 2>&1)"
  has "an empty argument and one with spaces and & arrive whole" "[][a b & c]"
  OUT="$(bash harness/bin/feature.sh test "$WID" 2>&1)"; has "messages show Windows paths" "in $MP"
  case "$OUT" in *"/mnt/"*) fail "a /mnt/ path in the output" "$OUT";; *) pass;; esac
  # 1.9.0: HYGIENE_CMD runs in Git Bash like the project's other commands; a tool that is not there is skipped.
  printf 'Built.\nChecks run:\n- bash test.sh: pass\n' > "$P/harness/progress/impl_$WID.md"
  printf '%s\n' "HYGIENE_CMD='echo \"hy=\${MSYSTEM:-none}|\$(cat \"\$HX_CHANGED_FILE\" | wc -l | tr -d \" \")\"; exit 3'" >> "$P/harness/config.sh"
  ok "ready with a hygiene report through WSL" bash harness/bin/feature.sh ready "$WID"; has "its exit code comes back and stops nothing" "reported something (exit 3)"
  eq "it ran in Git Bash and could read the changed-file list" "$(grep -cE '^  hy=MINGW64\|[1-9]' "$P/harness/progress/diffsum_$WID.md")" "1"
  printf '%s\n' 'HYGIENE_CMD="no-such-tool-190"' >> "$P/harness/config.sh"
  ok "ready without the tool" bash harness/bin/feature.sh ready "$WID"; has "says skipped" "Hygiene check: skipped"
  sed -i '/^HYGIENE_CMD=/d' "$P/harness/config.sh"
  OUT="$(printf '{"tool_name":"Read","tool_input":{"file_path":".env"}}' | CLAUDE_PROJECT_DIR="$WP" bash "$WP\\harness\\hooks\\secrets_guardian.sh" 2>&1)"; RC=$?
  eq "the hook started by a Windows path reads stdin in WSL and blocks" "$RC" "2"
  # An unusual length names this test's own process: other programs on the machine run sleep.exe too.
  printf 'sleep 61.73\n' > "$P/slow.sh"
  own_sleeps() { powershell.exe -NoProfile -Command "@(Get-CimInstance Win32_Process | Where-Object { \$_.Name -eq 'sleep.exe' -and \$_.CommandLine -like '*61.73*' }).Count" | tr -d '\r\n '; }
  sed -i 's/^TEST_COMMAND=.*/TEST_COMMAND="bash slow.sh"/' "$P/harness/config.sh"
  bash harness/bin/feature.sh test "$WID" >/dev/null 2>&1 & 
  sleep 8; n1="$(own_sleeps)"
  MSYS_NO_PATHCONV=1 wsl.exe --exec bash -c 'pkill -TERM -f "^bash /mnt/.*/My App . Co/proj/.*feature.sh test"' >/dev/null 2>&1; sleep 6
  n2="$(own_sleeps)"
  eq "a stop ends the Windows test process (sleep.exe before|after)" "$n1|$n2" "1|0"
  sed -i 's/^TEST_COMMAND=.*/TEST_COMMAND="bash test.sh"/' "$P/harness/config.sh"
fi
step "6b. Crash recovery: whole-file writes and the restart check, in WSL and in Git Bash"
cd "$P" || exit 1
HP="$P/harness/progress"
for r in auto 0; do
  OUT="$(HX_WSL=$r bash harness/bin/feature.sh add "Atomic $r" "it works" 2>&1)"; eq "add replaces features.json (HX_WSL=$r)" "$(grep -c "\"Atomic $r\"" harness/features.json) $(ls harness/features.json.tmp.* 2>/dev/null | wc -l | tr -d ' ')" "1 0"
  # Written before this machine started, by the other runtime: only a restart proves that owner dead.
  rt=msys; [ "$r" = 0 ] && rt=wsl
  mkdir -p "$HP/.testslot.7" "$HP/.testslot.8"; echo "999999 $rt" > "$HP/.testslot.7/pid"; echo "999999 $rt" > "$HP/.testslot.8/pid"; touch -t 202001010000 "$HP/.testslot.7/pid"
  echo "1577836800 999999 $rt" > "$HP/.active"
  OUT="$(HX_WSL=$r bash harness/bin/doctor.sh --recover 2>&1)"
  eq "recover: from before the restart is cleared, the other runtime's recent lock is kept (HX_WSL=$r)" "$([ -d "$HP/.testslot.7" ] && echo yes || echo no) $([ -d "$HP/.testslot.8" ] && echo yes || echo no) $([ -f "$HP/.active" ] && echo yes || echo no)" "no yes no"
  has "recover names the kept lock (HX_WSL=$r)" ".testslot.8"; rm -rf "$HP/.testslot.8"
done
: > .git/index.lock; OUT="$(bash harness/init.sh --brief 2>&1)"; has "the briefing names the git lock with its Windows path" "$MP/.git/index.lock"; eq "and leaves it" "$([ -f .git/index.lock ] && echo yes)" "yes"; rm -f .git/index.lock
step "7. The Git Bash route (HX_WSL=0, or RUN_IN_WSL=\"no\")"
HX_WSL=0 bash "$P/harness/bin/status.sh" --json > "$SCR/s0.json" 2>&1; eq "status --json in Git Bash" "$?" "0"
bash "$P/harness/bin/status.sh" --json > "$SCR/s1.json" 2>&1
eq "the same JSON either way" "$(sed '/"generated\|date\|time"/d' "$SCR/s0.json" | cksum)" "$(sed '/"generated\|date\|time"/d' "$SCR/s1.json" | cksum)"
cd "$SRC" || exit 1


step "done"
echo
echo "Passed: $PASS  Failed: $FAIL  (total $(( SECONDS - T0 ))s)"
[ "$FAIL" -eq 0 ] || { printf 'Failures:%s\n' "$FAILED"; exit 1; }
