#!/usr/bin/env bash
# harness/bin/lib.sh — shared helpers. Sourced by the other scripts; not run directly.
# ---- 1.7.0: on Windows, the harness scripts run in WSL when it can (INSTALL.md, "Upgrade to 1.7.0") ----
# Git Bash can start every program about a second slower (an antivirus scans each start); WSL starts them in
# under a millisecond. Nothing about the project changes: its own commands (TEST_COMMAND and the others) still
# run in Git Bash with the Windows toolchain (proj_sh), and git is the Windows git.exe. The fast path uses only
# bash built-ins. HX_WSL=0 (or RUN_IN_WSL="no" in harness/config.sh) keeps everything in Git Bash.
# _hx_mnt <path> -> REPLY: /c/x, C:/x or C:\x as /mnt/c/x; 1 when the path is not on a drive letter.
_hx_mnt() {
  local p="${1//\\//}" d
  case "$p" in
    /[A-Za-z]/*|/[A-Za-z]|[A-Za-z]:/*|[A-Za-z]:|/mnt/*) ;;
    /*) [ -n "${MSYSTEM:-}" ] || return 1      # a Git Bash mount such as /tmp: one fork to ask Git Bash
        if [ -d "$p" ]; then d="$(cd "$p" 2>/dev/null && pwd -W)"; else d="$(cd "${p%/*}" 2>/dev/null && pwd -W)/${p##*/}"; fi
        case "$d" in [A-Za-z]:/*) p="$d";; *) return 1;; esac;;
  esac
  case "$p" in
    /[A-Za-z]/*|/[A-Za-z]) d="${p:1:1}"; REPLY="/mnt/${d,,}${p:2}";;
    [A-Za-z]:/*|[A-Za-z]:) d="${p:0:1}"; REPLY="/mnt/${d,,}/${p:3}"; REPLY="${REPLY%/}";;
    *) return 1;;
  esac
  return 0
}
# _hx_win <path> -> REPLY: /mnt/c/x as C:/x; any other path as it is.
_hx_win() {
  case "$1" in
    /mnt/[a-z]/*) REPLY="${1:5:1}"; REPLY="${REPLY^^}:/${1:7}";;
    /mnt/[a-z]) REPLY="${1:5:1}"; REPLY="${REPLY^^}:/";;
    *) REPLY="$1";;
  esac
}
# _hx_wsl_probe <harness dir> — once per project and machine (spawns are fine here): can WSL run this script
# and reach git.exe and Git Bash? Writes progress/.wsl_ok: "ok <TAB> Git Bash as /mnt/..." or "no <TAB> - <TAB> why".
_hx_wsl_probe() {
  local f="$1/progress/.wsl_ok" root gb pm r
  mkdir -p "$1/progress" 2>/dev/null
  command -v wsl.exe >/dev/null 2>&1 || { printf 'no\t-\twsl.exe not found\n' > "$f"; return 0; }
  root="$(cygpath -m / 2>/dev/null)"; _hx_mnt "$root/bin/bash.exe" || { printf 'no\t-\tGit Bash is not on a drive letter\n' > "$f"; return 0; }
  gb="$REPLY"; _hx_mnt "$PWD" || { printf 'no\t-\tthe folder is not on a drive letter\n' > "$f"; return 0; }
  pm="$REPLY"
  r="$(MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' wsl.exe --exec bash -c 'cd "$1" && [ -x "$2" ] && git.exe --version >/dev/null 2>&1 && "$2" -c "exit 0" && [ "${BASH_VERSINFO[0]}" -ge 4 ] && command -v mkfifo >/dev/null && [ "$(printf x | sed -u "s#x#\\U&#")" = X ] && echo ok' _ "$pm" "$gb" 2>/dev/null | tr -d '\0\r')"
  if [ "$r" = "ok" ]; then printf 'ok\t%s\n' "$gb" > "$f"; else printf 'no\t-\tWSL could not reach the folder, git.exe or Git Bash, or lacks bash 4, mkfifo or GNU sed\n' > "$f"; fi
}
# _hx_to_wsl <the script's arguments> — exec the calling script in WSL; returns when it stays in Git Bash.
_hx_to_wsl() {
  local hd s st="" gb="" line v w
  hd="${_hx_lib%/*}"; [ "$hd" != "$_hx_lib" ] || hd=.; hd="$hd/.."
  if [ -f "$hd/config.sh" ]; then
    while IFS= read -r line || [ -n "$line" ]; do case "$line" in RUN_IN_WSL=*no*|RUN_IN_WSL=*off*) return 0;; esac; done < "$hd/config.sh"
  fi
  [ -f "$hd/progress/.wsl_ok" ] || _hx_wsl_probe "$hd"
  [ -f "$hd/progress/.wsl_ok" ] && IFS=$'\t' read -r st gb _ < "$hd/progress/.wsl_ok"
  [ "$st" = ok ] && [ -n "$gb" ] || return 0
  s="${_hx_caller//\\//}"; case "$s" in /*|[A-Za-z]:/*) ;; *) s="$PWD/$s";; esac   # C:\x\y from $CLAUDE_PROJECT_DIR too
  _hx_mnt "$s" || return 0; s="$REPLY"
  _hx_mnt "$PWD" || return 0
  printf -v HX_ARGV '%q ' "$@"      # wsl.exe refuses empty arguments: they travel in one variable
  # When the machine started: WSL cannot see that (its own VM restarts more often). Built-ins only.
  if [ -z "${HX_BOOT:-}" ] && { read -r v _ < /proc/uptime; } 2>/dev/null; then printf -v HX_BOOT '%(%s)T' -1; export HX_BOOT=$(( HX_BOOT - ${v%%.*} )); fi
  export HX_ARGV HX_IN_WSL=1 HX_GB="$gb"
  w="HX_ARGV:HX_IN_WSL:HX_GB"
  for v in ${!HX_@} ${!CLAUDE_@} ${!CODEX_@} ${!GIT_@}; do case "$v" in HX_ARGV|HX_IN_WSL|HX_GB) ;; *) w="$w:$v";; esac; done
  export WSLENV="${WSLENV:+$WSLENV:}$w"
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' MSYS2_ENV_CONV_EXCL='*' \
    exec wsl.exe --exec bash -c 'eval "set -- $HX_ARGV"; unset HX_ARGV
      # what the script prints shows Windows paths (C:/...), as in Git Bash: one sed per stream, in WSL
      x="s#/mnt/\([a-z]\)/#\U\1\E:/#g"
      exec {o}> >(exec sed -u "$x"); po=$!; exec {e}> >(exec sed -u "$x" >&2); pe=$!
      bash "$0" "$@" >&$o 2>&$e {o}>&- {e}>&-; r=$?
      exec {o}>&- {e}>&-; wait "$po" "$pe" 2>/dev/null; exit "$r"' "$s"
}
_hx_lib="${BASH_SOURCE[0]}"; _hx_caller="${BASH_SOURCE[1]:-}"
if [ -n "${MSYSTEM:-}" ] && [ -z "${HX_IN_WSL:-}" ] && [ -n "$_hx_caller" ] && [ "${HX_WSL:-auto}" != 0 ] && [ "${HX_WSL:-auto}" != off ]; then
  _hx_to_wsl "$@"
fi
# In WSL (re-run from Git Bash): git is the Windows git.exe, with /mnt/c/... arguments as C:/...
HX_RT=""; [ -n "${MSYSTEM:-}" ] && HX_RT=msys
if [ -n "${HX_IN_WSL:-}" ]; then
  HX_RT=wsl
  [ -n "${HX_FROM_WORKTREE:-}" ] && _hx_mnt "$HX_FROM_WORKTREE" && HX_FROM_WORKTREE="$REPLY"
  git() {
    local a b out=() w="${WSLENV:-}" v
    for a in "$@"; do
      case "$a" in
        /mnt/[a-z]/*|/mnt/[a-z]) _hx_win "$a"; a="$REPLY";;
        *=/mnt/[a-z]/*) b="${a#*=}"; _hx_win "$b"; a="${a%%=*}=$REPLY";;
      esac
      out+=("$a")
    done
    for v in ${!GIT_@}; do case "$v" in GIT_INDEX_FILE|GIT_DIR|GIT_WORK_TREE|GIT_OBJECT_DIRECTORY) w="$w:$v/p";; *) w="$w:$v";; esac; done
    WSLENV="$w" git.exe "${out[@]}"
  }
fi
# pid lines in lock and slot folders: "<pid> <runtime>". A pid of another runtime (Git Bash or WSL) cannot be
# checked from here: it counts as alive, so a live lock is never taken over (doctor names such a lock).
pid_line() { REPLY="$$${HX_RT:+ $HX_RT}"; }
owner_alive() {
  local p="${1%% *}" r=""
  [ "$p" = "$1" ] || r="${1#* }"
  [ -z "$r" ] || [ "$r" = "$HX_RT" ] || return 0
  [ -n "$p" ] && kill -0 "$p" 2>/dev/null
}
# _boot [host] -> REPLY: the epoch at which the machine started, "" when unknown. HX_BOOT comes from Git Bash (see
# _hx_to_wsl). Without it Linux asks /proc/uptime, which in a plain WSL shell is only its VM's: "host" leaves that out.
_boot() {
  local u
  REPLY="${HX_BOOT:-}"; [ -z "$REPLY" ] || return 0
  [ "$HX_RT" = wsl ] && return 0
  [ "${1:-}" = host ] && [ "$HX_RT" != msys ] && return 0
  { read -r u _ < /proc/uptime; } 2>/dev/null || return 0
  REPLY=$(( $(epoch) - ${u%%.*} ))
}
# owner_gone <pid line> <file> — for recovery only: the owner is dead, or the file is older than the machine's start
# (then no process of any runtime can own it, even when its pid is in use again).
owner_gone() {
  local REPLY m
  owner_alive "$1" || return 0
  _boot host; [ -n "$REPLY" ] || return 1
  m="$(file_epoch "$2")"; [ -n "$m" ] && [ "$m" -lt $(( REPLY - 60 )) ]
}
# proj_sh <folder> <command> — run one of the project's own commands there. In WSL it runs in Git Bash (the
# project's Windows toolchain: node, pnpm, git), with stdin from /dev/null. A guard ends it when the run is
# stopped: a WSL sleep holds the guard pipe (Git Bash's stdin) open, Git Bash blocks reading it (no polling),
# and when the pipe closes (a TERM, INT or HUP here closes it, and so does WSL going away) it stops the
# command's process group, as Ctrl-C does in Git Bash. A force-kill of the Windows process tree (taskkill /T)
# can leave a command running in WSL and in plain Git Bash alike: Git Bash detaches what it runs.
proj_sh() {
  if [ -z "${HX_IN_WSL:-}" ]; then ( cd "$1" && eval "$2" ); return; fi
  local w v cp rc
  _hx_win "$1"; local HX_PDIR="$REPLY"; local HX_PCMD="$2"
  w="HX_PDIR:HX_PCMD"
  for v in ${!HX_@}; do case "$v" in HX_PDIR|HX_PCMD|HX_IN_WSL|HX_ARGV|HX_GB|HX_RT) ;; HX_CHANGED_FILE) w="$w:$v/p";; *) w="$w:$v";; esac; done
  (
    export HX_PDIR HX_PCMD
    ff="${TMPDIR:-/tmp}/hx-guard.$$.$BASHPID.$RANDOM"; mkfifo "$ff" || exit 1
    sleep 2147483647 > "$ff" & sp=$!
    WSLENV="$w" "$HX_GB" -c 'cd "$HX_PDIR" || exit 1
      _c="$HX_PCMD"; unset HX_PDIR HX_PCMD MSYS_NO_PATHCONV MSYS2_ARG_CONV_EXCL MSYS2_ENV_CONV_EXCL   # set only to start WSL
      set -m; ( eval "$_c" ) < /dev/null & _j=$!; set +m
      { while IFS= read -r _l; do :; done
        kill -TERM -- "-$_j" 2>/dev/null || exit 0; sleep 3; kill -KILL -- "-$_j" 2>/dev/null; } <&0 & _g=$!
      wait "$_j"; _rc=$?; kill "$_g" 2>/dev/null; exit "$_rc"' < "$ff" & cp=$!
    _wk() { local n=0; kill "$sp" 2>/dev/null; while kill -0 "$cp" 2>/dev/null && [ $n -lt 20 ]; do sleep 0.5; n=$((n + 1)); done; rm -f "$ff"; }
    trap '_wk; exit 143' TERM INT HUP
    wait "$cp"; rc=$?; kill "$sp" 2>/dev/null; rm -f "$ff"; exit "$rc"
  )
}


HARNESS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$(cd "$HARNESS_DIR/.." && pwd)"


# 1.3.0: a script run inside a feature's worktree (<main>/.worktrees/<id>, PARALLEL > 1) works on
# the main folder's harness state: one features.json, one progress/, one lock. Only code and docs
# live in the worktree. Any other git worktree is left alone (it is a project folder of its own).
if [ -z "${HX_IN_MAIN:-}" ] && [ -f "$PROJECT_DIR/.git" ]; then
  _id="$(basename "$PROJECT_DIR")"; _wts="$(dirname "$PROJECT_DIR")"; _main="$(dirname "$_wts")"
  # The integration branch's worktree (.worktrees/_pr, final check) works on the main folder's state too.
  if [ "$(basename "$_wts")" = ".worktrees" ] && { [ -f "$_main/harness/progress/start_$_id" ] || { [ "$_id" = "_pr" ] && [ -f "$_main/harness/progress/integration.tsv" ]; }; }; then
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
SECURITY_REVIEW_MODE="high_risk_or_pr"   # or "every_task": who needs a security and test review of its own
REVIEW_GRANULARITY="final_check"         # "final_check": low and medium risk tasks wait on an integration branch for one
                                         # spec-vs-shipped check per pull request; "risk_based": one reviewer may approve
                                         # them together; "per_task": each task its own review
DOC_PASS_MODE="per_pr"                   # or "per_batch": when the documentation pass runs
MAX_FIX_ROUNDS=2                         # final check: fix rounds per criterion before it waits on the user
# Added in 1.7.0
PRE_REVIEW="yes"          # "yes": feature.sh review needs feature.sh ready (local checks, 0 AI tokens) on the same files
PRE_REVIEW_COMMAND=""     # the mechanical checks ready runs before any reviewer wakes, e.g. "pnpm lint && pnpm typecheck"
QUICK_TEST_COMMAND=""     # the fast tests feature.sh check runs while building; done and close --pr run TEST_COMMAND
# Added in 1.8.1
START_RUNGS=""            # "low=1 medium=2 high=4": starting rungs by position on MODEL_LADDER; "" = the 1.8.0 name rule
LOW_STEPUP_AFTER=0        # failed runs after which a low-risk task started below the medium rung moves up one rung (0 = off)
# Added in 1.9.0
HYGIENE_CMD=""            # optional report on dead code and copies (hygiene_run); it never decides a gate

if [ -f "$HARNESS_DIR/config.sh" ]; then
  # A config.sh without these lines is an older project: it must not enter team mode or lose a review gate unasked.
  PARALLEL=1; TESTS_AT_ONCE=1
  SECURITY_REVIEW_MODE="every_task"; REVIEW_GRANULARITY="per_task"; DOC_PASS_MODE="per_batch"; PRE_REVIEW="no"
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
# 1.7.0: "name:N" in SERIAL_RESOURCES = N lanes of that resource: up to N runs at once, each told its lane
# (HX_LANE, 1 to N) so it can use its own port or database. A bare name is one lane, as before. Everything
# else reads SERIAL_RESOURCES as bare names; SERIAL_LANES keeps "name:N" for the names with more than one.
SERIAL_RESOURCES_RAW="$SERIAL_RESOURCES"; SERIAL_LANES=""
_norm_lanes() {
  local e n out="" nog=""
  case $- in *f*) nog=1;; esac; set -f
  for e in ${SERIAL_RESOURCES//,/ }; do
    case "$e" in *:*) n="${e##*:}"; e="${e%%:*}"; case "$n" in ""|*[!0-9]*) n=1;; esac; [ "$n" -gt 1 ] 2>/dev/null && SERIAL_LANES="${SERIAL_LANES:+$SERIAL_LANES }$e:$n";; esac
    out="${out:+$out }$e"
  done
  SERIAL_RESOURCES="$out"; [ -n "$nog" ] || set +f
}
_norm_lanes
# lanes_of <resource> — how many runs of it may go at once (1 unless SERIAL_RESOURCES says name:N).
lanes_of() { local e; for e in $SERIAL_LANES; do [ "${e%%:*}" = "$1" ] && { echo "${e##*:}"; return 0; }; done; echo 1; }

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
# HX_TK (check, done, close, hook) and HX_TID (the feature or batch) name the run in progress/timing.tsv.
run_tests() {
  ( _t0=$SECONDS; _tw=0; _tk="${HX_TK:-test}"; _tid="${HX_TID:--}"
    if [ "${PARALLEL:-1}" -gt 1 ]; then
      _slot="$(test_slot "${HX_SLOT_WAIT:-$TEST_WAIT}")" || { timing "$_tk" "$_tid" 0 $(( SECONDS - _t0 )) 75; echo "$NO_SLOT_MSG after ${HX_SLOT_WAIT:-$TEST_WAIT}s (TESTS_AT_ONCE=$TESTS_AT_ONCE runs at once). Not counted as an attempt; run it again." >&2; exit 75; }
      trap 'rm -rf "$_slot"' EXIT
    fi
    _tw=$(( SECONDS - _t0 ))
    unset HX_IN_MAIN HX_FROM_WORKTREE   # a harness script the tests call in a worktree finds the main folder again
    _cmd="${HX_RUN_CMD:-$TEST_COMMAND}"; unset HX_RUN_CMD HX_TK HX_TID
    proj_sh "${1:-$PROJECT_DIR}" "$_cmd"; _rc=$?
    timing "$_tk" "$_tid" $(( SECONDS - _t0 - _tw )) "$_tw" "$_rc"
    exit "$_rc" )
}
# ---- 1.7.0: where the time goes (progress/timing.tsv: date TAB kind TAB id TAB run s TAB wait s TAB exit) ----
TIMING="$HARNESS_DIR/progress/timing.tsv"
# put_text <file> <text> — replace a state file in one step: the text (and a newline) goes to a temporary file in the
# same folder, is flushed to the disk (dd, because a rename alone can still leave an empty file after a power cut), and
# is renamed over the target. The old file stays whole until then. 1 when it could not be done; the old file is kept.
put_text() {
  local t="$1.tmp.$$${HX_RT:+.$HX_RT}" n=0
  if ! printf '%s\n' "$2" | dd of="$t" bs=65536 conv=fsync 2>/dev/null || [ ! -s "$t" ]; then
    printf '%s\n' "$2" 2>/dev/null > "$t" || { rm -f "$t"; echo "harness: could not write $1 (disk full, or no permission?); the old file is unchanged" >&2; return 1; }
  fi
  until mv -f "$t" "$1" 2>/dev/null; do   # on Windows a reader or an antivirus can hold the target for a moment
    n=$(( n + 1 )); [ "$n" -lt 10 ] || { rm -f "$t"; echo "harness: could not replace $1 (is it open in another program?); the old file is unchanged" >&2; return 1; }
    sleep 0.2
  done
}
# timing <kind> <id> <run seconds> <wait seconds> <exit code> — measured with bash SECONDS (no extra process).
# Never read as an attempt or a review: only score.sh --time reads it.
timing() {
  local l d old=""
  mkdir -p "$HARNESS_DIR/progress" 2>/dev/null
  printf -v l '%s\t%s\t%s\t%s\t%s\t%s' "$(today)" "$1" "${2:--}" "${3:-0}" "${4:-0}" "${5:-0}"
  # Test runs end outside the state lock, several at once: a lock of its own, or a rewrite would lose rows.
  d="$(take_slot "$TIMING.lock" 1 20)"
  [ ! -s "$TIMING" ] || old="$(tr -d '\0' < "$TIMING")"$'\n'   # a last line that was cut off gets its newline here
  put_text "$TIMING" "$old$l" 2>/dev/null
  [ -z "$d" ] || rm -rf "$d"
  return 0
}
# ---- approved automatic checks: cause TAB command TAB date ----
# harness/checks.tsv: this project's own (written by learn.sh check approve; a 4th column "global" asks the main
# harness to promote it). harness/global-checks.tsv (1.8.0): every project's, replaced by an upgrade, never edited
# here. For the same cause the project's line runs, not the global one.
CHECKS_TSV="$HARNESS_DIR/checks.tsv"
GCHECKS_TSV="$HARNESS_DIR/global-checks.tsv"
PROPOSALS="$HARNESS_DIR/memory/check-proposals.md"   # automatic checks proposed after a repeated root cause (learn.sh)
# cause_ok <tag> — a root-cause tag: kebab-case, 3 to 40 characters.
cause_ok() {
  case "$1" in ""|*[!a-z0-9-]*|-*|*-|*--*) return 1;; esac
  [ "${#1}" -ge 3 ] && [ "${#1}" -le 40 ]
}
# _checks_load — both files, without starting a process. CK_N checks in CK_CAUSE, CK_CMD, CK_FROM (project, global);
# CK_OVER: global causes this project replaced. CK_BAD: one "harness/<file> line <n>" per line that is not a check.
_checks_load() {
  local f from cause cmd rest n own=" "
  CK_N=0; CK_CAUSE=(); CK_CMD=(); CK_FROM=(); CK_OVER=" "; CK_BAD=""
  for from in project global; do
    f="$CHECKS_TSV"; [ "$from" = project ] || f="$GCHECKS_TSV"
    [ -f "$f" ] || continue
    n=0
    while IFS=$'\t' read -r cause cmd rest || [ -n "$cause$cmd" ]; do
      n=$(( n + 1 )); cause="${cause%$'\r'}"; cmd="${cmd%$'\r'}"
      [ -n "$cause$cmd" ] || continue
      case "$cause" in "#"*) continue;; esac
      { cause_ok "$cause" && [ -n "$cmd" ]; } || { CK_BAD="${CK_BAD}harness/${f##*/} line $n"$'\n'; continue; }
      if [ "$from" = project ]; then own="$own$cause "
      else case "$own" in *" $cause "*) CK_OVER="$CK_OVER$cause "; continue;; esac; fi
      CK_CAUSE[CK_N]="$cause"; CK_CMD[CK_N]="$cmd"; CK_FROM[CK_N]="$from"; CK_N=$(( CK_N + 1 ))
    done < "$f"
  done
}
# gcheck_has <cause> — the global checks have it (also when this project replaced it).
gcheck_has() {
  local c cmd
  _checks_load
  case "$CK_OVER" in *" $1 "*) return 0;; esac
  for (( c = 0; c < CK_N; c++ )); do [ "${CK_FROM[c]}" = global ] && [ "${CK_CAUSE[c]}" = "$1" ] && return 0; done
  return 1
}
# run_checks <folder> — run each approved check with bash -c in that folder (stdin closed). The first failure
# prints "check <cause> failed (exit n)" and returns 1; 0 when all pass or there are none. A line that is not
# "cause<TAB>command" fails too (fail closed): only commands the user approved ever run.
run_checks() {
  local dir="${1:-$PROJECT_DIR}" i rc t0=$SECONDS
  _checks_load
  [ "$CK_N" -gt 0 ] || [ -n "$CK_BAD" ] || return 0
  [ -d "$dir" ] || { echo "run_checks: no folder '$dir'"; return 1; }
  [ -z "$CK_BAD" ] || { echo "${CK_BAD%%$'\n'*} is not \"cause<TAB>command\": fix it with the user (bash harness/bin/doctor.sh)"; return 1; }
  for (( i = 0; i < CK_N; i++ )); do
    ( unset HX_IN_MAIN HX_FROM_WORKTREE; proj_sh "$dir" "${CK_CMD[i]}" ) < /dev/null
    rc=$?
    [ "$rc" -eq 0 ] || { timing checks "${HX_TID:--}" $(( SECONDS - t0 )) 0 "$rc"; echo "check ${CK_CAUSE[i]} failed (exit $rc)"; return 1; }
  done
  timing checks "${HX_TID:--}" $(( SECONDS - t0 )) 0 0
  return 0
}
# pending_checks — the proposals that wait for the user, with what the user needs to decide; nothing when none.
pending_checks() {
  [ -f "$PROPOSALS" ] || return 0
  awk '
    function out() {
      if (c == "" || st !~ /^proposed/) return
      if (!n++) print "Automatic checks waiting for the user (harness/memory/check-proposals.md):"
      print "  " n ". " c "  Scope: " (sc == "" ? "project" : sc) (ls == "" ? "" : "  Lessons: " ls)
      print "     Command: " (cmd == "" ? "(none yet: draft one first: bash harness/bin/learn.sh check propose " c " \"<one-line command>\" \"why\")" : cmd)
      print "     Why: " (why == "" ? "its root cause came back (read the lessons)" : why)
    }
    { sub(/\r$/, "") }
    /^## / { out(); c = substr($0, 4); sub(/[ \t]+$/, "", c); st = sc = cmd = why = ls = ""; next }
    /^Status: / { st = substr($0, 9) } /^Scope: / { sc = substr($0, 8) } /^Command: / { cmd = substr($0, 10) }
    /^Why: / { why = substr($0, 6) } /^Lessons: / { ls = substr($0, 10) }
    END { out(); if (n) {
      print "Show the user each one now, with its command and reason, and ask: Global, Project or Dismiss. Only the user decides; never approve one yourself."
      print "  Global (every project):      bash harness/bin/learn.sh check approve --global <cause>"
      print "  Project (only this one):     bash harness/bin/learn.sh check approve <cause>"
      print "  Dismiss (fixed in a script or a document): bash harness/bin/learn.sh check dismiss <cause> \"what was fixed\"" } }' "$PROPOSALS"
}
# file_epoch <file> — its modification time in seconds (GNU date, else BSD stat); nothing when unknown.
file_epoch() { date -r "$1" +%s 2>/dev/null || stat -f %m "$1" 2>/dev/null; }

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
    { [ -n "$owner" ] && owner_alive "$owner"; } || return 0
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
      if mkdir "$d" 2>/dev/null; then pid_line; echo "$REPLY" > "$d/pid"; echo "$d"; return 0; fi
      owner=""; { read -r owner < "$d/pid"; } 2>/dev/null
      if [ -n "$owner" ]; then empty[$n]=0; else empty[$n]=$(( ${empty[$n]:-0} + 1 )); fi
      if { [ -n "$owner" ] && ! owner_alive "$owner"; } || [ "${empty[$n]}" -gt 5 ]; then
        if mkdir "$d.take" 2>/dev/null; then
          [ -n "$owner" ] || sleep 1   # a slot made this very moment gets its pid meanwhile
          again=""; { read -r again < "$d/pid"; } 2>/dev/null
          if [ "$again" = "$owner" ] && { pid_line; echo "$REPLY" > "$d/pid"; } 2>/dev/null; then rmdir "$d.take" 2>/dev/null; echo "$d"; return 0; fi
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

# Pure bash (read, [[ =~ ]], parameter expansion): no process starts, which are slow on Windows.
# The file is read again on every call, so a change made in the same run is always seen.
# _feature_lines -> REPLY: the canonical feature lines, one per line with a trailing newline each.
_feature_lines() {
  local l t out=""
  REPLY=""
  [ -f "$FEATURES" ] || return 0
  while IFS= read -r l || [ -n "$l" ]; do
    l="${l//$'\r'/}"
    [[ $l =~ $FEATURE_RE ]] || continue
    t="${l%"${l##*[![:space:]]}"}"; [ "${t%,}" = "$t" ] || l="${t%,}"
    l="${l#"${l%%[![:space:]]*}"}"
    out="$out$l"$'\n'
  done < "$FEATURES"
  REPLY="$out"
}
feature_lines() { _feature_lines; printf '%s' "$REPLY"; }

features_valid() {
  local ids=0 canon=0 l s last=""
  [ -f "$FEATURES" ] || { echo "Missing harness/features.json"; return 1; }
  while IFS= read -r l || [ -n "$l" ]; do
    s="${l//\"id\"/}"; ids=$(( ids + ( ${#l} - ${#s} ) / 4 ))
    [[ $l == *[![:space:]]* ]] && last="$l"
  done < "$FEATURES"
  # An empty file, or one without its closing "] }", is what a power cut leaves: never read it as "no (more) features".
  last="${last//[[:space:]]/}"; s=""
  case "$last" in *']}]}') ;; '{"id":'*) s=cut;; *'}') ;; *) s=cut;; esac
  if [ -n "$s" ]; then
    echo "harness/features.json is empty or cut off (a crash while it was written?). Nothing was changed."
    echo "Show the user the last committed copy: git show HEAD:harness/features.json"
    echo "To go back to it (what changed since that commit is lost): git checkout HEAD -- harness/features.json"
    echo "Then compare it with the work in progress: bash harness/bin/doctor.sh --recover"
    return 1
  fi
  _feature_lines; s="$REPLY"
  while [ -n "$s" ]; do canon=$(( canon + 1 )); s="${s#*$'\n'}"; done
  if [ "$ids" != "$canon" ]; then
    echo "harness/features.json has $ids feature(s) but only $canon in the one-line format."
    echo "Fix it so each feature is on one line, as written by: bash harness/bin/feature.sh add"
    return 1
  fi
}

count_status() {
  local s l n=0
  _feature_lines; s="$REPLY"
  while [ -n "$s" ]; do l="${s%%$'\n'*}"; s="${s#*$'\n'}"; case "$l" in *"\"status\": \"$1\""*) n=$(( n + 1 ));; esac; done
  echo "$n"
}
FEATURE_ID_RE='^\{"id": "(F[0-9]+)"'
FEATURE_STATE_RE='^\{"id": "F[0-9]+", "status": "([a-z_]+)"'
feature_id()    { if [[ $1 =~ $FEATURE_ID_RE ]]; then printf '%s' "${BASH_REMATCH[1]}"; else printf '%s' "$1"; fi; }
feature_state() { if [[ $1 =~ $FEATURE_STATE_RE ]]; then printf '%s' "${BASH_REMATCH[1]}"; else printf '%s' "$1"; fi; }
feature_title() { printf '%s' "$1" | sed -E -e 's/^\{"id": "F[0-9]+", "status": "[a-z_]+", "title": "((\\.|[^"\\])*)".*$/\1/' -e 's/\\(.)/\1/g'; }
feature_by_id() {
  local s l
  _feature_lines; s="$REPLY"
  while [ -n "$s" ]; do l="${s%%$'\n'*}"; s="${s#*$'\n'}"; case "$l" in *"{\"id\": \"$1\", "*) printf '%s\n' "$l"; return 0;; esac; done
}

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
ACTIVE="$HARNESS_DIR/progress/.active"             # "<epoch> <pid> [runtime]" of the last harness action (not committed)
FSTART="$HARNESS_DIR/progress/.feature_start"      # "<id> <epoch>" written by feature.sh start
CATALOG="$HARNESS_DIR/memory/catalog.md"           # reusable requirements found in this project
GCATALOG="$HARNESS_DIR/memory/catalog-global.md"   # read-only copy of the main brain catalog
REQS="$HARNESS_DIR/docs/requirements.md"           # implemented requirements; done appends one line

if [ "${BASH_VERSINFO[0]}${BASH_VERSINFO[1]}" -ge 42 ]; then epoch() { printf '%(%s)T\n' -1; }; else epoch() { date +%s; }; fi   # no process start
# heartbeat — note that a session is working here. HX_NO_HEARTBEAT=1 turns it off (the installer).
heartbeat() {
  [ "${HX_NO_HEARTBEAT:-}" = "1" ] && return 0
  mkdir -p "$HARNESS_DIR/progress" 2>/dev/null
  local REPLY; pid_line
  echo "$(epoch) $REPLY" 2>/dev/null > "$ACTIVE" || true
}
# active_minutes — minutes since the last harness action, or nothing if none is recorded.
active_minutes() {
  _active_read && echo $(( ( $(epoch) - AC_AT ) / 60 ))
}
# _active_read -> AC_AT, AC_PID, AC_RT ("" = not recorded, a stamp of 1.8.1 or older); 1 when there is no stamp.
_active_read() {
  AC_AT=""; AC_PID=""; AC_RT=""
  { IFS=' ' read -r AC_AT AC_PID AC_RT < "$ACTIVE"; } 2>/dev/null
  AC_AT="${AC_AT%$'\r'}"; AC_PID="${AC_PID%$'\r'}"; AC_RT="${AC_RT%$'\r'}"
  case "$AC_AT" in ""|*[!0-9]*) return 1;; esac
}
# active_recover — remove a stale stamp. The pid is that of one harness command, gone seconds later while its session
# works on: a dead pid alone proves nothing. Stale: made before the machine started, or its owner is dead and it is
# older than ACTIVE_MINUTES. A pid of another runtime cannot be checked, and a stamp without an owner is left alone.
active_recover() {
  local REPLY
  _active_read && [ -n "$AC_PID" ] || return 1
  if [ "$AC_RT" = "$HX_RT" ]; then _boot; else _boot host; fi
  if [ -n "$REPLY" ] && [ "$AC_AT" -lt "$REPLY" ]; then rm -f "$ACTIVE"; return 0; fi
  owner_alive "$AC_PID${AC_RT:+ $AC_RT}" && return 1
  [ $(( ( $(epoch) - AC_AT ) / 60 )) -ge "$ACTIVE_MINUTES" ] || return 1
  rm -f "$ACTIVE"
}

# json_str <text> — a JSON string literal.
json_str() {
  local s="${1//$'\r'/}" t
  t="${s//$'\n'/}"; t="${t//$'\t'/}"
  if [[ $t == *[[:cntrl:]]* ]]; then   # rare: other control characters, removed by tr
    printf '"%s"' "$(printf '%s' "$s" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/\t/\\t/g' | tr -d '\000-\010\013\014\016-\037' | awk 'NR > 1 { printf "\\n" } { printf "%s", $0 }')"
    return
  fi
  # Pure bash (no process starts): the same result as the pipeline above.
  s="${s//\\/\\\\}"; s="${s//\"/\\\"}"; s="${s//$'\t'/\\t}"
  s="${s%$'\n'}"; s="${s//$'\n'/\\n}"
  printf '"%s"' "$s"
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
  # One cksum run for the files without a CR (a process start per file is slow on Windows); a file
  # with a CR is read through tr, so the value is the same either way.
  ( cd "$HARNESS_DIR/docs" 2>/dev/null || exit 0
    local f crs; local -a all=() plain=()
    while IFS= read -r f; do all+=("$f"); done <<EOF
$(find . -type f -name '*.md' | sed 's|^\./||' | LC_ALL=C sort)
EOF
    [ ${#all[@]} -gt 0 ] && [ -n "${all[0]}" ] || exit 0
    crs=$'\n'"$(LC_ALL=C grep -lU -e $'\r' -- "${all[@]}" 2>/dev/null)"$'\n'
    for f in "${all[@]}"; do case "$crs" in *$'\n'"$f"$'\n'*) ;; *) plain+=("$f");; esac; done
    # cksum prints "<crc> <size> <name>" in the order given: read it back line by line.
    local -a sums=(); local l i=0
    if [ ${#plain[@]} -gt 0 ]; then
      while IFS= read -r l; do sums+=("${l%% *}"); done <<EOF
$(cksum -- "${plain[@]}")
EOF
    fi
    for f in "${all[@]}"; do
      case "$crs" in
        *$'\n'"$f"$'\n'*) printf '%s\t%s\n' "$(tr -d '\r' < "$f" | cksum | cut -d ' ' -f 1)" "$f";;
        *) printf '%s\t%s\n' "${sums[$i]}" "$f"; i=$(( i + 1 ));;
      esac
    done )
}

# ---- 1.2.2: upgrade notice ----
# _main_dir -> REPLY: the main harness's folder (harness/.main), or "".
_main_dir() {
  REPLY="$(tr -d '\r\n' < "$HARNESS_DIR/.main" 2>/dev/null)"; [ -n "$REPLY" ] || return 0
  local m="$REPLY"
  [ -z "${HX_IN_WSL:-}" ] || _hx_mnt "$m" || REPLY="$m"
  return 0
}
# gchecks_vs_main — 0: harness/global-checks.tsv is the main harness's copy; 1: it differs; 2: no main harness to compare with.
gchecks_vs_main() {
  local f a b
  _main_dir; f="$REPLY/package/harness/global-checks.tsv"
  [ -n "$REPLY" ] && [ -f "$f" ] || return 2
  a="$(tr -d '\r' < "$f")"; b="$(tr -d '\r' 2>/dev/null < "$GCHECKS_TSV")"
  [ "$a" = "$b" ]
}
# upgrade_available -> the main harness's newer package version, or nothing.
upgrade_available() {
  local m v mine
  _main_dir; m="$REPLY"; [ -n "$m" ] || return 0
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
  pid_line; [ "$(cat "$LOCKDIR/pid" 2>/dev/null)" = "$REPLY" ] && return 0   # this script holds it already
  mkdir -p "$HARNESS_DIR/progress" 2>/dev/null
  while ! mkdir "$LOCKDIR" 2>/dev/null; do
    owner="$(cat "$LOCKDIR/pid" 2>/dev/null)"
    if [ -n "$owner" ] && ! owner_alive "$owner"; then rm -rf "$LOCKDIR"; continue; fi
    if [ -z "$owner" ] && [ "$waited" -ge 5 ]; then rm -rf "$LOCKDIR"; continue; fi
    [ "$waited" -ge "${LOCK_WAIT:-60}" ] && { echo "harness: another agent is changing the harness state (pid ${owner:-?}) for over ${LOCK_WAIT:-60}s. Try again; if no agent is running, delete harness/progress/.lock" >&2; exit 1; }
    sleep 1; waited=$(( waited + 1 ))
  done
  pid_line; echo "$REPLY" > "$LOCKDIR/pid"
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
# ---- 1.7.0: the pre-review gate. feature.sh ready runs the mechanical checks before a reviewer is woken ----
# _review_base <id> -> REPLY: the commit the feature's changes are measured from ("" when unknown).
_review_base() {
  local sb x
  REPLY=""
  if git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/harness/$1" 2>/dev/null; then
    sb=""; [ -f "$HARNESS_DIR/progress/start_$1" ] && IFS=' ' read -r x x x sb x < "$HARNESS_DIR/progress/start_$1"
    sb="${sb%"$CR"}"; [ -n "$sb" ] || sb="$(main_branch)"
    REPLY="$(git -C "$PROJECT_DIR" merge-base "harness/$1" "$sb" 2>/dev/null)"
  else
    REPLY="$(checkpoint_of "$1" 2>/dev/null)"
  fi
  return 0
}
# _work_tree <folder> -> REPLY: a git tree id of the files as they are now (committed or not, new files included,
# the harness state left out), made in a throw-away index: the same id means exactly the same files.
_work_tree() {
  local ix="$HARNESS_DIR/progress/.ready_index.$$"
  REPLY=""
  GIT_INDEX_FILE="$ix" git -C "$1" read-tree HEAD 2>/dev/null \
    && GIT_INDEX_FILE="$ix" git -C "$1" add -A -- . $(state_pathspec) 2>/dev/null \
    && REPLY="$(GIT_INDEX_FILE="$ix" git -C "$1" write-tree 2>/dev/null)"
  rm -f "$ix" "$ix.lock"
  [ -n "$REPLY" ]
}
# _pre_sum -> REPLY: a checksum of PRE_REVIEW_COMMAND, harness/checks.tsv and the global checks that run here; a
# changed command or check list is never taken as already run.
_pre_sum() {
  local i g=""
  _checks_load
  for (( i = 0; i < CK_N; i++ )); do [ "${CK_FROM[i]}" = project ] || g="$g${CK_CAUSE[i]}"$'\t'"${CK_CMD[i]}"$'\n'; done
  REPLY="$( { printf '%s\n' "${PRE_REVIEW_COMMAND:-}"; tr -d '\r' 2>/dev/null < "$CHECKS_TSV"; printf '%s' "$g"; } | cksum | cut -d ' ' -f 1)"
}
ready_file() { echo "$HARNESS_DIR/progress/ready_$1"; }
# ready_ok <id> — feature.sh ready passed on exactly these files, with the same commands. REPLY: why not.
ready_ok() {
  local t s now
  REPLY="no pre-review record"; [ -f "$(ready_file "$1")" ] || return 1
  IFS=$'\t' read -r t s _ < "$(ready_file "$1")"; s="${s%"$CR"}"
  _pre_sum; [ "$s" = "$REPLY" ] || { REPLY="PRE_REVIEW_COMMAND or an approved check (harness/checks.tsv, global-checks.tsv) changed since"; return 1; }
  _work_tree "$(feature_dir "$1")" || { REPLY="git could not read the files"; return 1; }
  [ "$t" = "$REPLY" ] || { REPLY="files changed since"; return 1; }
  return 0
}
# ---- 1.9.0: the hygiene check (HYGIENE_CMD: dead code, copied code; 0 AI tokens). A report, never a gate ----
# hygiene_run <folder> <id> — run HYGIENE_CMD there. HYG_LINE: one line on how it went ("" = not set); HYG_OUT: the
# last 40 lines it printed. Its exit code refuses nothing: these tools also report what was there before the change,
# and a project that wants a hard gate puts the command in PRE_REVIEW_COMMAND. Only a command that changes files is
# refused (return 1): nobody reviewed those changes. Not part of _pre_sum, so setting it asks for no new ready.
hygiene_run() {
  local rc a t0=$SECONDS
  HYG_LINE=""; HYG_OUT=""
  case "$HYGIENE_CMD" in *[![:space:]]*) ;; *) return 0;; esac
  _work_tree "$1"; a="$REPLY"
  HYG_OUT="$( ( unset HX_IN_MAIN HX_FROM_WORKTREE; proj_sh "$1" "$HYGIENE_CMD" ) < /dev/null 2>&1)"; rc=$?
  timing hygiene "$2" $(( SECONDS - t0 )) 0 "$rc"
  _work_tree "$1"
  if [ "$a" != "$REPLY" ]; then
    REPLY="HYGIENE_CMD changed files in $1 (a --fix option, or a report written into the project?). Undo those changes and make it only print, in harness/config.sh; nothing was recorded"
    return 1
  fi
  case "$rc" in
    0) HYG_LINE="passed (exit 0)";;
    126|127) HYG_LINE="skipped: the command could not be started (exit $rc)";;
    *) HYG_LINE="reported something (exit $rc)";;
  esac
  HYG_OUT="$(printf '%s\n' "$HYG_OUT" | tail -n 40)"
  return 0
}
# ---- 1.7.0: the quick tests while building (QUICK_TEST_COMMAND) ----
# full_only <files> — a changed file can change what every test sees (dependencies, build or test settings,
# the database): then check runs the full TEST_COMMAND. REPLY: the first such file.
full_only() {
  local f
  REPLY=""
  shopt -s nocasematch
  while IFS= read -r f; do
    case "/$f" in */package.json|*/pnpm-workspace.yaml|*lock.json|*lock.yaml|*.lock|*/tsconfig*.json|*.config.*|*/.env.example \
      |*.sql|*/migrations/*|*/harness/config.sh|*/makefile|*/dockerfile|*.csproj|*.sln|*/go.mod|*/go.sum|*/cargo.toml \
      |*/requirements*.txt|*/pyproject.toml|*/setup.py|*/gemfile|*/pom.xml|*/build.gradle*|*/.github/*) REPLY="$f"; shopt -u nocasematch; return 0;; esac
  done <<< "$1"
  shopt -u nocasematch; return 1
}
# ui_change <files> — a changed file is a screen, a component or a style: Checks run: must name a UI or e2e check.
ui_change() {
  local f
  shopt -s nocasematch
  while IFS= read -r f; do
    case "$f" in *.tsx|*.jsx|*.vue|*.svelte|*.astro|*.html|*.htm|*.css|*.scss|*.sass|*.less|*.xaml|*.razor|*.cshtml \
      |*/components/*|components/*|*/pages/*|pages/*|*/screens/*|screens/*|*/views/*|views/*) shopt -u nocasematch; return 0;; esac
  done <<< "$1"
  shopt -u nocasematch; return 1
}
# ---- crash recovery (init.sh and doctor.sh --recover) ----
# recovery_gitlocks — name each index.lock git left behind. Never deleted here: a git.exe cannot be seen from WSL.
recovery_gitlocks() {
  local g="$PROJECT_DIR/.git" f m
  if [ ! -d "$g" ]; then
    g="$(git -C "$PROJECT_DIR" rev-parse --git-common-dir 2>/dev/null)"; [ -n "$g" ] || return 0
    [ -z "${HX_IN_WSL:-}" ] || { _hx_mnt "$g" && g="$REPLY"; }
    case "$g" in /*|[A-Za-z]:*) ;; *) g="$PROJECT_DIR/$g";; esac
  fi
  for f in "$g/index.lock" "$g"/worktrees/*/index.lock; do
    [ -e "$f" ] || continue
    m="$(file_epoch "$f")"
    echo "Git lock: $f ($(( ( $(epoch) - ${m:-0} ) / 60 )) minute(s) old). Git refuses to work there while it exists. Only when no git command is running: rm -f \"$f\""
  done
}
# recovery_work [all] — each feature in progress with uncommitted files, and how to go on; "all": also those without.
# 1 when a worktree or a start record is missing.
recovery_work() {
  local id d n t rc=0 note
  for id in $(in_progress_ids); do
    t="$id $(feature_title "$(feature_by_id "$id")")"
    if ! has_wt "$id" && [ -f "$HARNESS_DIR/progress/current_$id.md" ]; then
      echo "$id is in progress, but its worktree $(wt_dir "$id") is missing (git worktree list; the user decides)."; rc=1; continue
    fi
    d="$(feature_dir "$id")"
    if has_wt "$id" && [ ! -s "$(start_file "$id")" ]; then
      echo "$id has a worktree but no start record (harness/progress/start_$id): its start was cut off, and no batch can be closed with it. Show the user; any work is in $d"; rc=1; continue
    fi
    if has_wt "$id"; then n="$(GIT_OPTIONAL_LOCKS=0 git -C "$d" status --porcelain -- . $(state_pathspec) 2>/dev/null)"
    else n="$(GIT_OPTIONAL_LOCKS=0 git_dirty_outside_harness)"; fi
    if [ -n "$n" ]; then n="$(printf '%s\n' "$n" | wc -l | tr -d ' ')"; elif [ "${1:-}" = all ]; then n=no; else continue; fi
    note="$(basename "$(current_file "$id")")"
    echo "$t: $n uncommitted file(s) in $d"
    git -C "$d" rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1 && echo "  A merge is not finished there: resolve and commit it first (git -C \"$d\" status)"
    if question_open "$id"; then echo "  Resume $id: it waits on the user: bash harness/bin/feature.sh answer $id \"...\""
    elif [ -n "$TEST_COMMAND" ]; then echo "  Resume $id: bash harness/bin/feature.sh test $id   (not an attempt), then go on at \"Next step\" in harness/progress/$note"
    else echo "  Resume $id: bash harness/bin/feature.sh where $id, then go on at \"Next step\" in harness/progress/$note"; fi
  done
  d="$(wt_dir _pr)"
  if [ -e "$d/.git" ] && [ -n "$(GIT_OPTIONAL_LOCKS=0 git -C "$d" status --porcelain -- . $(state_pathspec) 2>/dev/null)" ]; then
    echo "The integration folder $d has uncommitted files: git -C \"$d\" status"
  fi
  return $rc
}
# recover_locks — clear what a stopped harness command left in progress/: lock folders whose owner is gone, takeover
# guards and temporary files. One line for each; a lock whose owner may be alive is kept and named.
recover_locks() {
  local H="$HARNESS_DIR/progress" d owner again guards=() f
  for d in "$H"/.lock.take "$H"/.testslot.*.take "$H"/.serial.*.take "$H"/timing.tsv.lock.*.take; do [ -d "$d" ] && guards+=("$d"); done
  if [ ${#guards[@]} -gt 0 ]; then   # a live takeover lasts a second; what is still there then was left behind
    sleep 3
    for d in "${guards[@]}"; do rmdir "$d" 2>/dev/null && echo "cleared harness/progress/${d##*/} (a takeover that never ended)"; done
  fi
  for d in "$H"/.lock "$H"/.testslot.* "$H"/.serial.* "$H"/timing.tsv.lock.*; do
    [ -d "$d" ] || continue; case "$d" in *.take) continue;; esac
    owner=""; { read -r owner < "$d/pid"; } 2>/dev/null
    [ -n "$owner" ] || { sleep 1; { read -r owner < "$d/pid"; } 2>/dev/null; [ -d "$d" ] || continue; }   # made this moment: its pid follows
    if [ -n "$owner" ] && ! owner_gone "$owner" "$d/pid"; then
      echo "kept    harness/progress/${d##*/} (pid $owner may still be running; if no AI session is: rm -rf \"$d\")"; continue
    fi
    mkdir "$d.take" 2>/dev/null || continue   # the same guard take_slot uses: one takeover at a time
    again=""; { read -r again < "$d/pid"; } 2>/dev/null
    [ "$again" = "$owner" ] && rm -rf "$d" && echo "cleared harness/progress/${d##*/} (its owner${owner:+, pid $owner,} is gone)"
    rmdir "$d.take" 2>/dev/null
  done
  for f in "$FEATURES".tmp.* "$H"/*.tmp.* "$H"/.*.tmp.*; do
    [ -f "$f" ] || continue
    owner="${f##*.tmp.}"; owner="${owner/./ }"
    owner_gone "$owner" "$f" && rm -f "$f" && echo "cleared harness/${f#"$HARNESS_DIR"/} (a write that never ended)"
  done
  return 0
}
