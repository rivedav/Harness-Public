#!/usr/bin/env bash
# harness/bin/feature.sh — the only way features.json is changed.
#   feature.sh list | next
#   feature.sh add "title" ["criterion" ...] [--after F001,F002] [--fixes F003]
#                                                  (--fixes: the new feature fixes a defect that escaped the
#                                                  done feature F003; recorded as an escaped defect of F003)
#   feature.sh start <id> [--worktree]             team mode (PARALLEL > 1): a batch task gets its own worktree
#                                                  .worktrees/<id> (branch harness/<id>); with no batch open one
#                                                  feature runs alone, in the main folder unless --worktree
#   feature.sh where <id>                          the folder to work and test in, and where reports go
#   feature.sh sync <id>                           bring the main branch into the feature's worktree
#   feature.sh check <id>                          run the tests; a failure counts as an attempt
#   feature.sh ready <id>                          the mechanical checks before a review (PRE_REVIEW_COMMAND, checks.tsv)
#   feature.sh ask <id> [kind] "question for the user"   the feature waits until it is answered
#                                                  (DECIDE=advisor: kind required, one of security data money
#                                                  compliance permissions business irreversible)
#   feature.sh test <id>                           run the tests in the feature's folder; never an attempt
#   feature.sh serial <id> <resource> -- <command> [args...]
#                                                  run a command that needs a SERIAL_RESOURCES resource, in the
#                                                  feature's folder, one at a time across all features; never an
#                                                  attempt; exit code = the command's, 75 = no free turn in time
#   feature.sh model <id> <role>                   the model and effort for a helper (MODEL_LADDER, risk, step-ups)
#   feature.sh risk <id> low|medium|high "why"     record risk (the highest of scout, plan and this counts)
#   feature.sh stepup <id> "why"                   the next helpers run one rung higher
#   feature.sh park <id> "why"                     team mode: set a worktree feature aside (no seat); start resumes it
#   feature.sh answer <id> "the user's answer"     recorded in memory/decisions.md
#   feature.sh docs <id> updated "architecture design ..." | none "why no doc changes" | batch "docs"
#                                                  (batch: shared documents left to the documentation pass)
#   feature.sh roles <id> [role ...] | none "why"   which added roles this feature needs (no args: show)
#   feature.sh arbitrate <id> <kind> "question"   agents disagree: technical -> arbiter, other kinds -> user
#   feature.sh ruling <id>                         record the arbiter's ruling (A/B with evidence), else -> user
#   feature.sh review <id> APPROVE|REJECT "reasons" [harness|loop|graph]
#   feature.sh review F001,F002 APPROVE "reasons"  a combined review: low and medium risk tasks of the open batch
#                                                  (REVIEW_GRANULARITY="risk_based"; a REJECT names one task)
#   feature.sh done <id> "one-line summary"
#   feature.sh usage <id> --tokens N [--note "tool"]   the tokens the AI tool showed for this feature (when it shows them)
#   feature.sh rollback <id> "why it is being abandoned" [harness|loop|graph]
#
# Gates: after a rollback or a REJECT a lesson is due; done needs green tests, an APPROVE, a docs
# record, a "Verdict: PASS" report per required added role (a roles record names them; a role whose paths:
# match a changed file must be in it; with SECURITY_REVIEW_MODE="high_risk_or_pr" see _lean; one combined
# report may cover several tasks of the open batch), and no open question; MAX_ATTEMPTS failing runs, or
# the same failure three times in a row, turn into a question for the user. Done also runs the checks the
# user approved (harness/checks.tsv). REVIEW_GRANULARITY="final_check" (team mode): batch tasks start from
# and are merged into the integration branch, not the user's branch; a low or medium risk task of the open
# batch needs no APPROVE at done (the final check, batch.sh final, covers it); high risk tasks keep their own.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)
. "$(dirname "${BASH_SOURCE[0]}")/teamlib.sh"

die() { echo "feature.sh: $1" >&2; exit 1; }
esc() { printf '%s' "$1" | tr '\n\t\r' '   ' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }
oneline() { printf '%s' "$1" | tr '\n\r\t' '   '; }

# write_features — reads feature lines on stdin, rewrites features.json.
write_features() {
  local n=0 old=0 body="" line REPLY
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    body="${body:+$body,$NL}  $line"; n=$(( n + 1 ))
  done
  _feature_lines
  while [ -n "$REPLY" ]; do old=$(( old + 1 )); REPLY="${REPLY#*$'\n'}"; done
  # No command removes a feature: fewer lines mean the text that came in was cut off.
  [ "$n" -ge "$old" ] || { echo "harness/features.json was not changed: only $n of its $old features arrived" >&2; return 1; }
  put_text "$FEATURES" "{ \"features\": [$NL${body:+$body$NL}] }"
}

set_status() { # <id> <new status>
  feature_lines | sed -E "s/^(\{\"id\": \"$1\", \"status\": \")[a-z_]+\"/\1$2\"/" | write_features || die "could not set $1 to $2 in harness/features.json; nothing more was done."
}

reset_current() { put_text "$CURRENT" "# Current Session$NL$NL(no work in progress)"; }
# wt_commit <id> <message> — commit the worktree's work on its branch (never the harness state files).
wt_commit() {
  local d; d="$(wt_dir "$1")"
  git -C "$d" add -A -- . $(state_pathspec) || return 1
  git -C "$d" diff --cached --quiet && return 0
  hx_git -C "$d" commit -q -m "$2" || { echo "git commit failed in $d (is your git user.name / user.email set? the author is you)" >&2; return 1; }
}
# last_kind <id> <kind> ... — which of these score kinds came last for the feature (since its start).
last_kind() { local id="$1"; shift; [ -f "$SCORES" ] || return 0; tr -d "\r" < "$SCORES" | awk -F "\t" -v id="$id" -v ks=" $* " '$3 == id { if ($2 == "start") k = ""; else if (index(ks, " " $2 " ")) k = $2 } END { print k }'; }
# finish_state <id> — drop the per-feature start files and close its current-work note.
finish_state() {
  local c; c="$(current_file "$1")"
  rm -f "$(start_file "$1")" "$HARNESS_DIR/progress/docbase_$1.tsv" "$HARNESS_DIR/progress/checksbase_$1"
  [ -f "$FSTART" ] && [ "$(cut -d " " -f 1 < "$FSTART")" = "$1" ] && rm -f "$FSTART" "$DOCBASE"
  if [ "$c" = "$CURRENT" ]; then reset_current; else mkdir -p "$HARNESS_DIR/progress/archive"; [ -f "$c" ] && mv "$c" "$HARNESS_DIR/progress/archive/current_${1}_$(date +%Y%m%d%H%M%S).md"; fi
  rm -f "$HARNESS_DIR/progress/parked_$1"
}

# The approved automatic checks: only the user changes them (learn.sh check approve; the global ones: an upgrade
# from the main harness), never a feature.
CHECKS_REL="harness/checks.tsv"; GCHECKS_REL="harness/global-checks.tsv"
checks_sum() { if [ -f "$1" ]; then tr -d '\r' < "$1" | cksum | cut -d ' ' -f 1; else echo none; fi; }
# checks_unchanged <id> — both files of the main folder (the ones that run) are as they were at start. REPLY: the one that is not. checks.tsv
# may have got the user's approval since; global-checks.tsv may have been replaced by an upgrade (then it is the main
# harness's copy). For a feature in its own worktree the committed file is fine too: the main folder goes on
# meanwhile (a pull, an upgrade that was saved), and only an unsaved change there is suspect. A record from before 1.8.0 has one line: the global file is not compared.
_checks_saved() { has_wt "$1" && [ -z "$(git -C "$PROJECT_DIR" status --porcelain -- "$2" 2>/dev/null)" ]; }
checks_unchanged() {
  local a="" b=""
  { IFS= read -r a; IFS= read -r b; } < "$HARNESS_DIR/progress/checksbase_$1"
  a="${a%$'\r'}"; b="${b%$'\r'}"
  [ "$a" = "$(checks_sum "$CHECKS_TSV")" ] || checks_approved_since_start "$1" || _checks_saved "$1" "$CHECKS_REL" || { REPLY="$CHECKS_REL"; return 1; }
  [ -z "$b" ] || [ "$b" = "$(checks_sum "$GCHECKS_TSV")" ] || gchecks_vs_main || _checks_saved "$1" "$GCHECKS_REL" || { REPLY="$GCHECKS_REL"; return 1; }
  return 0
}
# checks_approved_since_start <id> — the user approved (or removed) a check after the feature started (scores.tsv order).
checks_approved_since_start() {
  [ -f "$SCORES" ] || return 1
  tr -d '\r' < "$SCORES" | awk -F '\t' -v id="$1" '$2 == "start" && $3 == id { a = 0 } $2 == "check_approve" || $2 == "check_reject" { a = 1 } END { exit !a }'
}
CHECKS_MSG="only \`bash harness/bin/learn.sh check approve\` (the user) changes approved checks, and only an upgrade from the main harness the global ones. Undo that change (or, after an upgrade, upgrade again from the main harness), then done again."

# refuse <id> <reason> — log a refused "done" (so the scorecard counts it) and stop.
refuse() { log_event feature_done_refused "$1 $2"; score refused "$1" "$2"; die "$2"; }

# last_of <id> <event...> — the last of these events recorded since the last start (event<TAB>detail).
last_of() {
  local id="$1"; shift
  [ -f "$SCORES" ] || return 0
  tr -d '\r' < "$SCORES" | awk -F '\t' -v id="$id" -v ev=" $* " '
    $3 == id { if ($2 == "start") v = ""; else if (index(ev, " " $2 " ")) v = $2 "\t" $4 } END { print v }'
}
rejects_since_start() {
  [ -f "$SCORES" ] || { echo 0; return; }
  tr -d '\r' < "$SCORES" | awk -F '\t' -v id="$1" '$3 == id { if ($2 == "start") n = 0; else if ($2 == "reject") n++ } END { print n + 0 }'
}

# _lean <id> -> LEAN, what SECURITY_REVIEW_MODE="high_risk_or_pr" changes for this feature. high: the
# security-reviewer is always required. light (documents and styles only): neither of COMBINED_ROLES is, unless
# the record names it. "": the rules of "every_task". Remembered: call it before any $(...).
LEAN=""; LEAN_ID=""
_lean() {
  [ "$LEAN_ID" = "$1" ] && return 0
  LEAN=""; LEAN_ID="$1"
  sec_lean || return 0
  [ -f "$HARNESS_DIR/roles/security-reviewer.md" ] || [ -f "$HARNESS_DIR/roles/test-reviewer.md" ] || return 0
  _review_risk "$1"
  if [ "$REPLY" = high ]; then LEAN=high; elif light_change "$1"; then LEAN=light; fi
}
# owed_roles <id> always|paths -> the added roles that "required: always" or their paths: ask for, as _lean leaves them.
owed_roles() {
  local r
  _lean "$1"
  for r in $(if [ "$2" = always ]; then always_roles; else path_roles "$1"; fi); do
    case "$LEAN" in
      light) case "$COMBINED_ROLES" in *" $r "*) continue;; esac;;
      high) [ "$r" = security-reviewer ] && continue;;   # named once, below
    esac
    echo "$r"
  done
  [ "$2" = always ] && [ "$LEAN" = high ] && [ -f "$HARNESS_DIR/roles/security-reviewer.md" ] && echo security-reviewer
  return 0
}
# required_roles <id> -> the added roles this feature needs: the roles record plus "always" roles.
required_roles() {
  local rec
  rec="$(last_of "$1" roles | cut -f 2)"
  case "$rec" in none:*|"") rec="";; esac
  { printf '%s\n' $rec; owed_roles "$1" always; } | grep -v '^$' | sort -u
}
# unlisted_roles <id> -> roles whose paths: match a changed file but that its record (or "always") does not name.
unlisted_roles() {
  local r req out=""; req=" $(required_roles "$1" | tr '\n' ' ') "
  for r in $(owed_roles "$1" paths); do case "$req" in *" $r "*) ;; *) out="$out $r";; esac; done
  echo "${out# }"
}
# role_state <id> <role> -> PASS | why it is not PASS. The newer of its own report and the batch's combined one counts.
role_state() {
  local f v; f="$(role_report "$2" "$1")"
  if _combined_covers "$1" "$2"; then
    _combined_report "$2"; { [ ! -f "$f" ] || [ "$REPLY" -nt "$f" ]; } && f="$REPLY"
  fi
  if [ ! -f "$f" ]; then
    v=""
    case "$COMBINED_ROLES" in *" $2 "*)
      _lean "$1"
      sec_lean && team_on && [ "$LEAN" != high ] && [ -f "$(start_file "$1")" ] && ! is_parked "$1" && batch_lists "$1" \
        && v=", or the batch's combined harness/progress/$2_$BREC_ID.md with $1 in its Covers: line";;
    esac
    echo "no report (harness/progress/$2_$1.md$v)"; return
  fi
  sf="$(start_file "$1")"; [ -f "$sf" ] || { [ -f "$FSTART" ] && [ "$(cut -d " " -f 1 < "$FSTART")" = "$1" ] && sf="$FSTART"; }
  [ -f "$sf" ] && [ "$sf" -nt "$f" ] && { echo "report is older than the start of $1"; return; }
  [ -f "$HARNESS_DIR/progress/impl_$1.md" ] && [ "$HARNESS_DIR/progress/impl_$1.md" -nt "$f" ] && { echo "report is older than impl_$1.md (run the role again on the latest change)"; return; }
  v="$(report_verdict "$f")"
  case "$v" in PASS) echo PASS;; FINDINGS) echo "FINDINGS open (fix them, then run the role again)";; *) echo "no \"Verdict: PASS\" or \"Verdict: FINDINGS (n)\" line";; esac
}

# write_review <id> <feature line> <verdict> <reasons> [batch] — progress/review_<id>.md; the one before it is archived.
write_review() {
  local review="$HARNESS_DIR/progress/review_$1.md"
  if [ -f "$review" ]; then
    mkdir -p "$HARNESS_DIR/progress/archive"
    mv "$review" "$HARNESS_DIR/progress/archive/review_${1}_$(date +%Y%m%d%H%M%S).md"
  fi
  printf '%s\n\nFeature: %s — %s\nDate: %s\n%sReasons: %s\n' "$3" "$1" "$(feature_title "$2")" "$(today)" \
    "${5:+Combined review of batch: $5$NL}" "$(oneline "$4")" > "$review"
}
# combined_review <id,id,...> <verdict> <reasons> — one APPROVE for several low and medium risk tasks of the open batch.
combined_review() {
  local i l ids="" list
  if final_mode; then
    [ "$2" = "APPROVE" ] || die "a REJECT names one task: bash harness/bin/feature.sh review <id> REJECT \"reasons\"."
    die "REVIEW_GRANULARITY=\"final_check\": low and medium risk tasks of the batch need no combined review; they are finished without one and the final check covers them before the pull request: bash harness/bin/batch.sh final. A high risk task gets a review of its own: bash harness/bin/feature.sh review <id> APPROVE|REJECT \"reasons\""
  fi
  review_lean || die "a combined review needs REVIEW_GRANULARITY=\"risk_based\" in harness/config.sh. Review each task on its own: bash harness/bin/feature.sh review <id> APPROVE|REJECT \"reasons\""
  [ "$2" = "APPROVE" ] || die "a REJECT names one task: bash harness/bin/feature.sh review <id> REJECT \"reasons\". Approve the others without it."
  _words "$1"; list="$REPLY"
  while [ -n "$list" ]; do
    i="${list%%"$NL"*}"; list="${list#*"$NL"}"
    case " $ids " in *" $i "*) ;; *) ids="${ids:+$ids }$i";; esac
  done
  [ -n "$ids" ] || die "$REVIEW_USAGE"
  # Every id is checked before anything is written.
  set -f
  for i in $ids; do
    l="$(feature_by_id "$i")"; [ -n "$l" ] || die "no feature $i"; parked_die "$i"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$i is $(feature_state "$l"); only an in_progress feature can be reviewed"
    { team_on && batch_lists "$i"; } || die "$i is not a task of the open batch: it gets a review of its own"
    _review_risk "$i"; [ "$REPLY" != high ] || die "$i is high risk: it gets a review of its own"
  done
  for i in $ids; do
    write_review "$i" "$(feature_by_id "$i")" APPROVE "$3" "$BREC_ID"
    score approve "$i" "combined: ${ids// /,}"; log_event review_approve "$i combined: ${ids// /,}"
  done
  echo "APPROVE recorded for ${ids// /, } (a combined review). The leader can now finish them one at a time: bash harness/bin/feature.sh done <id> \"summary\""
}
REVIEW_USAGE='usage: feature.sh review <id> APPROVE|REJECT "reasons and the test result you saw" [harness|loop|graph]
       feature.sh review F001,F002 APPROVE "reasons"   (a combined review of low and medium risk tasks of the open batch)'

layer_ok() { case "${1:-}" in ""|harness|loop|graph) return 0;; esac; return 1; }


feature_criteria() { # <line> -> criteria joined with "; "
  printf '%s' "$1" | sed -E -e 's/, "after": \[[^]]*\]\}$/}/' -e 's/^.*"criteria": \[(.*)\]\}$/\1/' \
    -e 's/^"//' -e 's/"$//' -e 's/", "/; /g' -e 's/\\(.)/\1/g'
}

# show_lessons <id> — the cause-tagged lessons that fit this feature (lessons_for, at most 5); nothing when none.
show_lessons() {
  local ls; ls="$(lessons_for "$1" 2>/dev/null | head -n 5)"
  [ -z "$ls" ] || printf 'Lessons to read first:\n%s\n' "$ls"
  return 0
}

# ask_user <id> <question> <layer> [kind] — the feature waits on the user (used by ask and by escalation).
ask_user() {
  local f; f="$(question_file "$1")"
  mkdir -p "$HARNESS_DIR/progress"
  { printf '# Question for the user\n\nFeature: %s — %s\nAsked: %s\nLayer: %s\n' \
      "$1" "$(feature_title "$(feature_by_id "$1")")" "$(today)" "${3:--}"
    [ -n "${4:-}" ] && printf 'Kind: %s\n' "$4"
    printf 'Question: %s\n' "$(oneline "$2")"
  } > "$f"
  log_event feature_ask "$1 $2"
  score ask "$1" "$2"
  # Team mode: a feature with its own worktree is parked while it waits, so the batch goes on.
  if team_on && has_wt "$1" && [ "$(feature_state "$(feature_by_id "$1")")" = "in_progress" ]; then
    park_feature "$1" "waits on the user: $(oneline "$2")"
    echo "$1 is parked: it waits on the user and holds no seat; the rest of the batch goes on. Once answered: bash harness/bin/feature.sh start $1"
  fi
}
# park_feature <id> <why> — status back to pending, progress/parked_<id> says why. Worktree, branch,
# start file, current note, reports and every record since the start stay (start <id> resumes).
park_feature() {
  state_lock
  set_status "$1" pending
  printf '%s %s\n' "$(epoch)" "$(oneline "$2")" > "$HARNESS_DIR/progress/parked_$1"
  score park "$1" "$2"; log_event feature_park "$1 $2"
}
# parked_die <id> — refuse a command for a parked feature, with the way back.
parked_die() {
  is_parked "$1" || return 0
  local why; why="$(cut -d ' ' -f 2- < "$HARNESS_DIR/progress/parked_$1" 2>/dev/null | tr -d '\r')"
  die "$1 is parked (${why:-set aside}). Resume it first: bash harness/bin/feature.sh start $1"
}
USER_KINDS="${DISPUTE_KINDS#technical }"   # what only the user decides

# record_attempt <id> <test output> <exit code> — count a failing run; escalate when stuck.
record_attempt() {
  local id="$1" sig n prev reps
  sig="$(printf '%s\n' "$2" | failure_signature)"
  prev="$(last_signatures "$id" | tail -n 2)"
  score attempt "$id" "sig=$sig exit=$3"
  n="$(attempts_since_start "$id")"
  reps="$(printf '%s\n%s\n' "$prev" "$sig" | grep -c "^$sig\$")"
  echo "Attempt $n of $MAX_ATTEMPTS for $id failed (exit $3)."
  # 1.8.1: a low-risk task that START_RUNGS starts below the medium rung moves up one rung after
  # LOW_STEPUP_AFTER failed attempts, whatever DECIDE says: the cheap start never costs a question.
  if [ "${LOW_STEPUP_AFTER:-0}" -gt 0 ] && [ "$n" -ge "$LOW_STEPUP_AFTER" ] && [ "$n" -lt "$MAX_ATTEMPTS" ] \
     && [ "$(effective_risk "$id")" = low ]; then
    _start_rungs
    if [ "$RG_LOW" -lt "$RG_WORK" ] && [ "$(rung_for "$id" implementer)" -lt "$RG_WORK" ]; then
      score stepup "$id" "auto: low-risk start"; score resume "$id" "after step-up"
      log_event feature_stepup "$id auto: low-risk start"
      echo "STEP UP (low-risk start): the next implementer of $id runs one rung higher: $(model_line "$id" implementer)."
      echo "Attempts start again."
      return 0
    fi
  fi
  # DECIDE=advisor: a stuck feature first moves to a stronger model; the user only at the top rung.
  if { [ "$reps" -ge 3 ] || [ "$n" -ge "$MAX_ATTEMPTS" ]; } && [ "$DECIDE" = "advisor" ] \
     && [ "$(rung_for "$id" implementer)" -lt "$(ladder_size)" ]; then
    local why="no progress"; [ "$reps" -ge 3 ] || why="attempt limit"
    score stepup "$id" "auto: $why"; score resume "$id" "after step-up"
    log_event feature_stepup "$id auto: $why"
    echo "STEP UP ($why): $id is not handed to the user yet. The next implementer runs one rung higher: $(model_line "$id" implementer)."
    echo "Attempts start again. Change the approach, not just the details."
    return 0
  fi
  if [ "$reps" -ge 3 ]; then
    ask_user "$id" "The same test failure happened 3 times in a row on $id. Change the approach, roll back, or give more information?" loop
    score escalate "$id" "layer=loop no progress"
    echo "NO PROGRESS: the same failure 3 times in a row. $id now waits on the user (see harness/progress/question_$id.md)."
    echo "Tell the user what you tried, and stop."
  elif [ "$n" -ge "$MAX_ATTEMPTS" ]; then
    ask_user "$id" "$id still fails after $n attempts. Change the approach, roll back, or continue?" loop
    score escalate "$id" "layer=loop attempt limit"
    echo "ATTEMPT LIMIT reached. $id now waits on the user (see harness/progress/question_$id.md)."
    echo "Tell the user what you tried, and stop."
  elif [ "$reps" -ge 2 ]; then
    echo "NO PROGRESS: same failure as the last attempt. Change the approach, not just the details."
  fi
}

msg="$(features_valid)" || die "$msg"
cmd="${1:-list}"; [ $# -gt 0 ] && shift
# One writer at a time; reading, test runs (check) and serial runs do not lock.
case "$cmd" in list|next|check|done|where|test|model|serial) ;; roles) [ $# -gt 1 ] && state_lock;; *) state_lock;; esac   # done locks after its tests

case "$cmd" in
  list)
    feature_lines | while IFS= read -r l; do
      id="$(feature_id "$l")"; extra=""
      [ -n "$(feature_after "$l")" ] && extra=" (after $(feature_after "$l"))"
      question_open "$id" && extra="$extra [WAITING ON USER]"
      is_parked "$id" && extra="$extra [PARKED]"
      printf '%s  %-11s  %s%s\n' "$id" "$(feature_state "$l")" "$(feature_title "$l")" "$extra"
    done
    ;;

  next)
    # Features in progress first (several when PARALLEL > 1), then the next one that may start.
    ids="$(in_progress_ids)"
    for id in $ids; do
      l="$(feature_by_id "$id")"; w=""; has_wt "$id" && w=" [code: $(wt_dir "$id")]"
      if question_open "$id"; then echo "waiting $id $(feature_title "$l") — question: $(question_text "$id")"
      else echo "in_progress $id $(feature_title "$l")$w"; fi
    done
    n="$(printf '%s' "$ids" | grep -c . || true)"
    [ "$n" -gt 0 ] && [ "$n" -ge "$PARALLEL" ] && exit 0
    l="$(next_ready)"
    [ -n "$l" ] && { echo "pending $(feature_id "$l") $(feature_title "$l")"; exit 0; }
    [ "$n" -gt 0 ] && exit 0
    if [ "$(count_status pending)" -gt 0 ]; then echo "none ready (pending features wait on dependencies or on the user)"
    else echo "none"; fi
    ;;

  add)
    title=""; crits=(); after=""; fixes=""
    addusage='usage: feature.sh add "title" ["criterion" ...] [--after F001,F002] [--fixes F003]'
    while [ $# -gt 0 ]; do
      case "$1" in
        --after) [ $# -ge 2 ] || die "$addusage"; after="${2:-}"; shift 2;;
        --fixes) [ $# -ge 2 ] || die "$addusage"; fixes="${2:-}"; shift 2;;
        *) if [ -z "$title" ]; then title="$1"; else crits+=("$1"); fi; shift;;
      esac
    done
    [ -n "$title" ] || die "$addusage"
    if [ -n "$fixes" ]; then
      # An escaped defect: a feature already done let it through. Checked before anything is written.
      printf '%s' "$fixes" | grep -qE '^F[0-9]+$' || die "--fixes takes one feature id like F003 (got '$fixes')"
      fl="$(feature_by_id "$fixes")"; [ -n "$fl" ] || die "--fixes: no feature $fixes"
      [ "$(feature_state "$fl")" = "done" ] || die "--fixes: $fixes is $(feature_state "$fl"), not done. A defect of a feature still in progress is fixed in that feature."
    fi
    deps=""
    for d in $(printf '%s' "$after" | tr ',' ' '); do
      printf '%s' "$d" | grep -qE '^F[0-9]+$' || die "--after takes feature ids like F001,F002 (got '$d')"
      [ -n "$(feature_by_id "$d")" ] || die "--after: no feature $d"
      [ -n "$deps" ] && deps="$deps, "
      deps="$deps\"$d\""
    done
    max="$(feature_lines | sed -E 's/^\{"id": "F0*([0-9]+)".*$/\1/' | sort -n | tail -n 1)"
    id="$(printf 'F%03d' $(( ${max:-0} + 1 )))"
    crit=""
    for c in ${crits[@]+"${crits[@]}"}; do
      [ -n "$crit" ] && crit="$crit, "
      crit="$crit\"$(esc "$c")\""
    done
    tail=""; [ -n "$deps" ] && tail=", \"after\": [$deps]"
    { feature_lines; printf '{"id": "%s", "status": "pending", "title": "%s", "criteria": [%s]%s}\n' "$id" "$(esc "$title")" "$crit" "$tail"; } | write_features || die "the feature was not added."
    log_event feature_add "$id"
    echo "Added $id"
    if [ -n "$fixes" ]; then
      score escaped "$fixes" "$id"; log_event escaped "$fixes $id"
      echo "Recorded: $id fixes a defect that escaped $fixes (counted by bash harness/bin/score.sh --batches)."
    fi
    ;;

  start)
    id="${1:-}"; wtopt="${2:-}"
    [ -n "$id" ] && { [ -z "$wtopt" ] || [ "$wtopt" = "--worktree" ]; } || die "usage: feature.sh start <id> [--worktree]"
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"
    state="$(feature_state "$l")"
    [ "$state" = "in_progress" ] && { echo "$id is already in progress"; exit 0; }
    [ "$state" = "pending" ] || die "$id is $state, not pending"
    open_ids="$(in_progress_ids | tr '\n' ' ')"; n_open="$(printf '%s' "$open_ids" | wc -w | tr -d ' ')"
    use_wt="no"
    if [ "$PARALLEL" -le 1 ]; then
      [ -z "$wtopt" ] || die "--worktree is for team mode (PARALLEL above 1 in harness/config.sh)."
      [ "$n_open" -eq 0 ] || die "${open_ids% } is still in progress. Finish it first (one feature at a time; PARALLEL=1)."
    else
      # Team mode: a task of the open (checked) batch starts in its own worktree; with no batch
      # open, one feature runs alone (in the main folder unless --worktree).
      _batch_rec
      if [ -n "$BREC_ID" ]; then
        batch_has "$id" || die "$id is not in batch $BREC_ID, which is open (harness/progress/batch.md). It goes in a later batch: finish this one, run bash harness/bin/batch.sh close, then plan again."
        batch_unchanged || die "harness/progress/batch.md changed after its check. Check it again first: bash harness/bin/batch.sh check"
        [ "$n_open" -lt "$PARALLEL" ] || die "$n_open features in progress (${open_ids% }); PARALLEL=$PARALLEL. Finish one first."
        if [ "$n_open" -gt 0 ]; then
          _eff_risk "$id"
          if [ "$REPLY" = "high" ]; then
            others=""; for o in $open_ids; do _risk_conflict "$id" "$o" && others="$others $o"; done
            [ -z "$others" ] || die "$id is high risk: it runs alone (only low-risk tasks may run beside it). Finish${others} first, or move $id to Later and run bash harness/bin/batch.sh check again."
          fi
          # Against the running tasks too: one may have become high risk, or (for a parked task that
          # resumes) have joined the batch with overlapping claims while this one held no fence.
          for o in $open_ids; do
            _risk_conflict "$id" "$o" && die "$o is high risk: it runs alone (only low-risk tasks may run beside it). Finish or park it first, then start $id."
            _clash "$id" "$o" plan && die "$id and $o claim the same ($REPLY). Finish $o first, or move $id to Later and run bash harness/bin/batch.sh check again."
          done
        fi
        use_wt="yes"
      else
        [ "$n_open" -eq 0 ] || die "${open_ids% } is in progress. In team mode a feature outside a batch runs alone: finish it first, or plan a batch after it (bash harness/bin/batch.sh)."
        { [ "$wtopt" = "--worktree" ] || is_parked "$id"; } && use_wt="yes"
      fi
      for o in $open_ids; do has_wt "$o" || die "$o is in progress in the main folder (started without a worktree). Finish it before starting features in parallel."; done
    fi
    due="$(lesson_due)"
    [ -z "$due" ] || die "a lesson is due ($due). Record what went wrong first: bash harness/bin/learn.sh \"what failed and what to do instead\""
    question_open "$id" && die "$id waits on the user: $(question_text "$id")"
    open="$(deps_open "$l")"
    [ -z "$open" ] || die "$id comes after $open, which is not done yet"
    if is_parked "$id"; then
      # Resume a parked feature: same worktree, branch and records; only the attempt count restarts.
      w="$(wt_dir "$id")"; readd=""
      if ! has_wt "$id"; then
        git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$(wt_branch "$id")" \
          || die "$id is parked, but its branch $(wt_branch "$id") is gone. Ask the user: roll it back (feature.sh rollback $id \"why\") and plan it again."
        git -C "$PROJECT_DIR" worktree prune 2>/dev/null
        git -C "$PROJECT_DIR" worktree add -q "$w" "$(wt_branch "$id")" || die "git worktree add failed; $id stays parked."
        readd="yes"
      fi
      set_status "$id" in_progress
      rm -f "$HARNESS_DIR/progress/parked_$id"
      score resume "$id" "unparked"; log_event feature_resume "$id"
      echo "Resumed $id in $w (branch $(wt_branch "$id")). Its records since it started still count (review, docs, roles); attempts start again."
      echo "Bring in what was merged meanwhile, then run the tests: bash harness/bin/feature.sh sync $id"
      show_lessons "$id"
      if [ -n "$readd" ] && [ -n "$WORKTREE_SETUP" ]; then
        rm -rf "$LOCKDIR"; trap - EXIT
        echo "Running WORKTREE_SETUP in $w ..."
        so="$(proj_sh "$w" "$WORKTREE_SETUP" 2>&1)" \
          && echo "WORKTREE_SETUP done." \
          || echo "WARNING: WORKTREE_SETUP failed in $w (not counted as an attempt):$(printf '\n%s' "$so" | tail -n 10)"
      fi
      exit 0
    fi
    # Checkpoint: where the project was before this feature touched it.
    sha="$(git_head)"; clean="no"
    [ -n "$sha" ] && [ -z "$(git_dirty_outside_harness)" ] && clean="yes"
    where="$PROJECT_DIR"; sbr="$(main_branch)"
    if [ "$use_wt" = "yes" ]; then
      # The feature works in its own worktree on branch harness/<id>, made from the last commit.
      [ -n "$sha" ] || die "PARALLEL needs a git repository with at least one commit."
      [ -n "$(main_branch)" ] || die "PARALLEL needs the main folder on a branch (not a detached HEAD)."
      [ -z "$(git_dirty_outside_state)" ] || die "uncommitted changes (code, docs, roles or skills): the worktree starts from the last commit and would miss them. Commit them first (the user decides):$(printf "\n%s" "$(git_dirty_outside_state | head -n 10)")"
      # Final check mode: while an integration branch is open, tasks start from it (and done merges there).
      sbr="$(start_ref)"
      if [ "$sbr" != "$(main_branch)" ]; then
        [ -n "$sbr" ] && sha="$(git -C "$PROJECT_DIR" rev-parse --verify -q "refs/heads/$sbr^{commit}")" \
          || die "the integration branch ${sbr:-(none)} is not there; nothing was started. Ask the user (bash harness/bin/doctor.sh shows the state)."
        idirty="$(git -C "$(int_dir)" status --porcelain -- . $(state_pathspec) 2>/dev/null)"
        [ -z "$idirty" ] || die "uncommitted changes in the integration folder $(int_dir): the worktree would miss them. Commit them first (a fix: bash harness/bin/batch.sh fixed <n>):$(printf "\n%s" "$(printf '%s\n' "$idirty" | head -n 10)")"
      fi
      git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$(wt_branch "$id")" && die "branch $(wt_branch "$id") already exists. Ask the user whether to delete it or rename it."
      ex="$(git -C "$PROJECT_DIR" rev-parse --git-path info/exclude)"; case "$ex" in /*|[A-Za-z]:*) ;; *) ex="$PROJECT_DIR/$ex";; esac
      mkdir -p "$(dirname "$ex")"; grep -qxF '/.worktrees/' "$ex" 2>/dev/null || echo '/.worktrees/' >> "$ex"
      git -C "$PROJECT_DIR" worktree add -q -b "$(wt_branch "$id")" "$(wt_dir "$id")" "$sha" \
        || die "git worktree add failed; nothing was started."
      where="$(wt_dir "$id")"
    fi
    set_status "$id" in_progress
    note="$(
      printf '# Current Session\n\nFeature: %s — %s\nStarted: %s\n' "$id" "$(feature_title "$l")" "$(today)"
      printf 'Checkpoint: %s (clean: %s)\n' "${sha:-none}" "$clean"
      [ "$where" = "$PROJECT_DIR" ] || printf 'Code folder: %s (branch %s)\nReports: %s/progress/\n' "$where" "$(wt_branch "$id")" "$HARNESS_DIR"
      printf 'Plan: (one line; the leader fills this in)\nNext step: (keep this current, so a new session can resume)\nBlockers: none\n' )"
    put_text "$(current_file "$id")" "$note"
    put_text "$(start_file "$id")" "$(epoch) ${sha:-none} $clean $sbr"
    { checks_sum "$CHECKS_TSV"; checks_sum "$GCHECKS_TSV"; } > "$HARNESS_DIR/progress/checksbase_$id"   # done compares
    rm -f "$FSTART" "$DOCBASE"
    docs_snapshot > "$(docbase_file "$id")"
    log_event feature_start "$id $(feature_title "$l")"
    score start "$id"
    echo "Started $id. Checkpoint ${sha:-none} (clean: $clean). Write the plan in harness/progress/$(basename "$(current_file "$id")")."
    [ "$where" = "$PROJECT_DIR" ] || echo "Code folder: $where (branch $(wt_branch "$id")). Work and test there; reports go to $HARNESS_DIR/progress/."
    [ "$sbr" = "$(main_branch)" ] || echo "Made from the integration branch $sbr (final check mode): done merges $id there, not into $(main_branch)."
    [ "$PARALLEL" -gt 1 ] && [ "$use_wt" = "no" ] && echo "Team mode: $id runs alone, in the main folder (no batch is open). A batch can start once it is done."
    [ "$clean" = "yes" ] || echo "Note: there is no clean git checkpoint, so 'feature.sh rollback' will not be able to restore files."
    show_lessons "$id"
    if [ "$where" != "$PROJECT_DIR" ] && [ -n "$WORKTREE_SETUP" ]; then
      # Outside the lock: an install step can take longer than other agents wait.
      rm -rf "$LOCKDIR"; trap - EXIT
      echo "Running WORKTREE_SETUP in $where ..."
      so="$(proj_sh "$where" "$WORKTREE_SETUP" 2>&1)" \
        && echo "WORKTREE_SETUP done." \
        || echo "WARNING: WORKTREE_SETUP failed in $where (not counted as an attempt):$(printf '\n%s' "$so" | tail -n 10)"
    fi
    ;;

  ready)
    # 1.7.0: the mechanical checks, run here before any reviewer or added role is woken (they cost no AI tokens).
    # Records harness/progress/ready_<id> (the files' tree id and the commands' checksum) only after all passed;
    # feature.sh review refuses while it is missing or the files or commands changed since.
    id="${1:-}"; [ -n "$id" ] || die "usage: feature.sh ready <id>"
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); ready runs for a feature in progress"
    question_open "$id" && die "$id waits on the user: $(question_text "$id")"
    imp="$HARNESS_DIR/progress/impl_$id.md"
    [ -f "$imp" ] || die "no harness/progress/impl_$id.md yet: the implementer writes it (harness/roles/implementer.md, step 6) before the review."
    cr="$(tr -d '\r' < "$imp" | awk '/^[#*_ ]*Checks run:/ { on = 1; next } on && /^[#*_ ]*[A-Z][A-Za-z ]*:/ { on = 0 } on && /^[[:space:]]*[-*] / { print }')"
    [ -n "$cr" ] || die "harness/progress/impl_$id.md has no \"Checks run:\" list (implementer step 4b): one bullet per check, with its command and result, or why it could not run. Send it back to the implementer."
    dir="$(feature_dir "$id")"; files="$(changed_files "$id")"
    # The changed-file list, for PRE_REVIEW_COMMAND and HYGIENE_CMD as for QUICK_TEST_COMMAND.
    cf="$HARNESS_DIR/progress/.changed_$id"; printf '%s\n' "$files" > "$cf"; export HX_CHANGED_FILE="$cf"
    if ui_change "$files"; then
      printf '%s\n' "$cr" | grep -Eiq 'e2e|end-to-end|playwright|cypress|browser|layout|screenshot|visual|\bui\b|a11y|accessib|axe|storybook|could not run|cannot run' \
        || die "$id changes screens or styles, but its \"Checks run:\" list names no UI, layout, end-to-end or accessibility check (or why one could not run). Send it back to the implementer (step 4b)."
    fi
    _work_tree "$dir" || die "git could not read the files in $dir."
    before="$REPLY"; t0=$SECONDS; out=""
    if [ -n "$PRE_REVIEW_COMMAND" ]; then
      echo "Running the pre-review checks in $dir: $PRE_REVIEW_COMMAND"
      out="$( ( unset HX_IN_MAIN HX_FROM_WORKTREE; proj_sh "$dir" "$PRE_REVIEW_COMMAND" ) < /dev/null 2>&1)"; rc=$?
      timing precheck "$id" $(( SECONDS - t0 )) 0 "$rc"
      if [ $rc -ne 0 ]; then
        printf '%s\n' "$out" | tail -n 40
        log_event feature_ready "$id fail"
        die "the pre-review checks fail (PRE_REVIEW_COMMAND, exit $rc). No reviewer is needed yet: the implementer fixes this, then: bash harness/bin/feature.sh ready $id"
      fi
    fi
    ck="$(HX_TID="$id" run_checks "$dir" 2>&1)"; rc=$?
    if [ $rc -ne 0 ]; then
      printf '%s\n' "$ck" | tail -n 40; log_event feature_ready "$id fail"
      die "an approved check fails (harness/checks.tsv, global-checks.tsv). The implementer fixes it, then: bash harness/bin/feature.sh ready $id"
    fi
    _work_tree "$dir" || die "git could not read the files in $dir."
    [ "$REPLY" = "$before" ] || die "the pre-review checks changed files in $dir (a formatter or --fix?). Keep or undo those changes, then run ready again; nothing was recorded."
    tree="$REPLY"
    hygiene_run "$dir" "$id" || die "$REPLY."   # 1.9.0: a report for the summary below; its exit code stops nothing
    _pre_sum; sum="$REPLY"; _review_base "$id"; base="$REPLY"
    ds="$HARNESS_DIR/progress/diffsum_$id.md"
    {
      echo "# Diff summary of $id (feature.sh ready; read this first, open files only where needed)"
      echo
      echo "Files: tree $tree. Measured from: ${base:-unknown}. Folder: ${dir#"$PROJECT_DIR"/}"
      echo "Already passed here, do not run again: ${PRE_REVIEW_COMMAND:-no PRE_REVIEW_COMMAND set}; approved checks (harness/checks.tsv, global-checks.tsv): $CK_N."
      echo
      echo "## Changed files"
      if [ -n "$base" ]; then git -C "$dir" -c core.quotePath=false diff --stat=100 --no-renames "$base" -- . $(state_pathspec) 2>/dev/null | tail -n 60; fi
      nf="$(git -C "$dir" -c core.quotePath=false ls-files --others --exclude-standard -- . $(state_pathspec) 2>/dev/null)"
      [ -z "$nf" ] || { echo "New files not yet added:"; printf '%s\n' "$nf" | head -n 40 | sed 's/^/  /'; }
      echo
      echo "## Changed places (hunk headers)"
      if [ -n "$base" ]; then
        git -C "$dir" -c core.quotePath=false diff -U0 --no-renames "$base" -- . $(state_pathspec) 2>/dev/null \
          | awk '/^\+\+\+ b\// { f = substr($0, 7) } /^@@/ { sub(/^@@ [^@]* @@ ?/, ""); print "  " f ": " $0 }' | head -n 120
      fi
      echo
      echo "## Checks run (from impl_$id.md)"
      printf '%s\n' "$cr"
      if [ -n "$HYG_LINE" ]; then
        echo
        echo "## Hygiene (HYGIENE_CMD): $HYG_LINE"
        echo "Dead or copied code, old findings included; never a gate by itself. Judge only what $id added or left behind."
        [ -z "$HYG_OUT" ] || printf '%s\n' "$HYG_OUT" | sed 's/^/  /'
      fi
    } > "$ds"
    printf '%s\t%s\t%s\n' "$tree" "$sum" "$(now)" > "$(ready_file "$id")"
    log_event feature_ready "$id pass"
    [ -z "$HYG_LINE" ] || echo "Hygiene check: $HYG_LINE; it stops nothing. Its output is in harness/progress/diffsum_$id.md."
    echo "READY for review: $id. The pre-review checks passed here (0 AI tokens). Give the reviewer and the added roles harness/progress/diffsum_$id.md first."
    ;;

  check)
    id="${1:-}"; [ -n "$id" ] || die "usage: feature.sh check <id>"
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); check runs for the feature in progress"
    question_open "$id" && die "$id waits on the user: $(question_text "$id")"
    [ -n "$TEST_COMMAND" ] || die "no test command. Set TEST_COMMAND in harness/config.sh."
    # 1.7.0: QUICK_TEST_COMMAND runs only the tests of the changed files while building; done and close --pr
    # always run the full TEST_COMMAND on the exact commit that is merged, so no gate depends on this run.
    run="$TEST_COMMAND"; kind="check"; why=""
    if [ -n "$QUICK_TEST_COMMAND" ]; then
      files="$(changed_files "$id")"
      if [ -z "$files" ]; then why="no changed file yet"
      elif full_only "$files"; then why="$REPLY changed: it can change what every test sees"
      else
        run="$QUICK_TEST_COMMAND"; kind="quick"
        cf="$HARNESS_DIR/progress/.changed_$id"; printf '%s\n' "$files" > "$cf"
        export HX_CHANGED_FILE="$cf" HX_CHANGED="$(printf '%s\n' "$files" | tr '\n' ' ')"; HX_CHANGED="${HX_CHANGED% }"
      fi
      [ -z "$why" ] || echo "The full TEST_COMMAND runs instead of QUICK_TEST_COMMAND ($why)."
    fi
    slot_note
    out="$(HX_TK=$kind HX_TID="$id" HX_RUN_CMD="$run" run_tests "$(feature_dir "$id")" 2>&1)"; rc=$?
    if no_slot "$out" "$rc"; then printf '%s\n' "$out" | tail -n 3; exit 75; fi   # waiting for a slot is not a failure
    if [ $rc -ne 0 ] && [ "$KNOWN_RED" = "yes" ]; then
      printf '%s\n' "$out" | tail -n 30
      echo "Tests fail (exit $rc), accepted by KNOWN_RED=yes: no attempt counted. Make the feature's own tests pass."
      exit 0
    fi
    if [ $rc -eq 0 ]; then
      score check_pass "$id" "${kind#check}"; qt=""; [ "$kind" = quick ] && qt=" quick"; log_event feature_check "$id pass$qt"
      if [ "$kind" = quick ]; then
        echo "PASS (quick: $QUICK_TEST_COMMAND, $(printf '%s\n' "$files" | wc -l | tr -d ' ') changed file(s)). done runs the full TEST_COMMAND before the merge. Attempts so far: $(attempts_since_start "$id") of $MAX_ATTEMPTS."
      else echo "PASS ($TEST_COMMAND). Attempts so far: $(attempts_since_start "$id") of $MAX_ATTEMPTS."; fi
    else
      printf '%s\n' "$out" | tail -n 30
      log_event feature_check "$id fail $rc"
      record_attempt "$id" "$out" "$rc"
      exit 1
    fi
    h="$(over_budget "$id")"
    [ -n "$h" ] && echo "OVER BUDGET: $id started $h hour(s) ago (budget $FEATURE_BUDGET_HOURS). Ask the user whether to continue."
    exit 0
    ;;

  ask)
    # ask <id> [kind] "question" [layer]; a kind is one of USER_KINDS (DECIDE=advisor requires one).
    id="${1:-}"; kind=""; q="${2:-}"; layer="${3:-}"
    case " $USER_KINDS " in *" ${2:-} "*) [ -n "${3:-}" ] && { kind="$2"; q="$3"; layer="${4:-}"; };; esac
    [ -n "$id" ] && [ -n "$q" ] || die 'usage: feature.sh ask <id> [kind] "question for the user"'
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"
    [ "$(feature_state "$l")" = "done" ] && die "$id is done"
    question_open "$id" && die "$id already waits on the user: $(question_text "$id")"
    if [ "$DECIDE" = "advisor" ] && [ -z "$kind" ]; then
      die "DECIDE=advisor: only these questions go to the user: $USER_KINDS. Name the kind: feature.sh ask $id <kind> \"...\". A technical or planning question goes to the arbiter: bash harness/bin/feature.sh arbitrate $id technical \"option A ..., option B ...\"; or decide it yourself and record it in harness/memory/decisions.md."
    fi
    ask_user "$id" "$q" "$layer" "$kind"
    echo "$id now waits on the user. Ask them, then record the answer: bash harness/bin/feature.sh answer $id \"...\""
    ;;

  test)
    # Reviewers and checkers run the tests here: in the feature's folder, never counted as an attempt.
    id="${1:-}"; [ -n "$id" ] || die "usage: feature.sh test <id>"
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); test runs for a feature in progress"
    [ -n "$TEST_COMMAND" ] || die "no test command. Set TEST_COMMAND in harness/config.sh."
    slot_note
    out="$(HX_TK=test HX_TID="$id" run_tests "$(feature_dir "$id")" 2>&1)"; rc=$?
    printf '%s\n' "$out" | tail -n 30
    no_slot "$out" "$rc" && exit 75
    if [ $rc -eq 0 ]; then echo "PASS ($TEST_COMMAND) in $(feature_dir "$id"). Not counted as an attempt."
    else echo "FAIL ($TEST_COMMAND, exit $rc) in $(feature_dir "$id"). Not counted as an attempt."; exit 1; fi
    ;;

  serial)
    # A command that uses a SERIAL_RESOURCES resource (a lane, a port, a database): one at a time
    # across all features. Never an attempt, never scored.
    usage='usage: feature.sh serial <id> <resource> -- <command> [args...]'
    id="${1:-}"; res="${2:-}"; [ -n "$id" ] && [ -n "$res" ] && [ "${3:-}" = "--" ] && [ $# -gt 3 ] && [ -n "$4" ] || die "$usage"
    shift 3
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); serial runs for a feature in progress"
    is_serial "$res" || die "$res is not a serial resource. Add it to SERIAL_RESOURCES in harness/config.sh (now: ${SERIAL_RESOURCES:-none})."
    st0=$SECONDS
    lv="HX_LANE_${res//-/_}"; lanes="$(lanes_of "$res")"
    case " ${HX_SERIAL_HELD:-} " in *" $res "*) lane="${!lv:-1}";; *)   # a run inside a run keeps its lane
      sw="${HX_SLOT_WAIT:-$SERIAL_WAIT}"; lock=""; pre="$(serial_prefix "$res")"
      # Only a lock of this process is removed, whatever moment it stops at. While the command still
      # runs, bash handles a TERM after it ends, so the resource is never freed under a running command.
      pid_line; me="$REPLY"
      trap '[ -n "$lock" ] && [ "$(cat "$lock/pid" 2>/dev/null)" = "$me" ] && rm -rf "$lock"' EXIT
      trap 'exit 130' INT; trap 'exit 143' TERM; trap 'exit 129' HUP
      busy=0; n=1
      while [ "$n" -le "$lanes" ]; do
        owner="$(cat "$pre.$n/pid" 2>/dev/null)"
        [ -d "$pre.$n" ] && { [ -z "$owner" ] || owner_alive "$owner"; } && busy=$(( busy + 1 ))
        n=$(( n + 1 ))
      done
      if [ "$busy" -ge "$lanes" ] && [ "$sw" -gt 0 ]; then
        if [ "$lanes" -gt 1 ]; then echo "All $lanes lanes of $res are busy: waiting up to ${sw}s for one (not an attempt) ..." >&2
        else echo "$res is busy with another run: waiting up to ${sw}s for it (not an attempt) ..." >&2; fi
      fi
      lock="$(take_slot "$pre" "$lanes" "$sw")" \
        || { timing "serial:$res" "$id" 0 $(( SECONDS - st0 )) 75; echo "harness: no free $res after ${sw}s $SERIAL_BUSY_MSG. Nothing was run and nothing was recorded; run it again." >&2; exit 75; }
      lane="${lock##*.}";;
    esac
    stw=$(( SECONDS - st0 ))
    # The command is a run of its own: a harness script it calls in the worktree finds the main folder again.
    ( unset HX_IN_MAIN HX_FROM_WORKTREE
      case " ${HX_SERIAL_HELD:-} " in *" $res "*) ;; *) export HX_SERIAL_HELD="${HX_SERIAL_HELD:+$HX_SERIAL_HELD }$res";; esac
      export HX_LANE="$lane" "$lv=$lane"   # 1.7.0: which lane of the resource this run holds (1 when it has one)
      cd "$(feature_dir "$id")" || exit 1
      if [ -n "${HX_IN_WSL:-}" ]; then   # the Windows toolchain, in Git Bash
        if [ $# -eq 1 ]; then proj_sh . "$1"; else printf -v c '%q ' "$@"; proj_sh . "$c"; fi; exit
      fi
      if [ $# -eq 1 ]; then exec bash -c "$1"; else exec bash -c '"$@"' bash "$@"; fi )
    rc=$?
    timing "serial:$res" "$id" $(( SECONDS - st0 - stw )) "$stw" "$rc"
    log_event feature_serial "$id $res exit=$rc"
    exit "$rc"
    ;;

  model)
    # The model and effort the leader gives a helper for this feature (Claude Code: Agent model/effort).
    id="${1:-}"; role="${2:-}"
    [ -n "$id" ] && [ -n "$role" ] || die "usage: feature.sh model <id> <role>   (scout, implementer, reviewer, documenter, arbiter or an added role)"
    [ -n "$(feature_by_id "$id")" ] || die "no feature $id"
    case "$role" in scout|implementer|reviewer|documenter|arbiter) ;; *) [ -f "$HARNESS_DIR/roles/$role.md" ] || die "no role $role (harness/roles/$role.md)";; esac
    model_line "$id" "$role"
    ;;

  risk)
    id="${1:-}"; lvl="$(printf '%s' "${2:-}" | tr '[:upper:]' '[:lower:]')"; why="${3:-}"
    case "$lvl" in low|medium|high) ;; *) lvl="";; esac
    [ -n "$id" ] && [ -n "$lvl" ] && [ -n "$why" ] || die 'usage: feature.sh risk <id> low|medium|high "why"'
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"
    [ "$(feature_state "$l")" = "done" ] && die "$id is done"
    score risk "$id" "$lvl $(oneline "$why")"; log_event feature_risk "$id $lvl"
    eff="$(effective_risk "$id")"
    echo "Risk recorded for $id: $lvl. It counts as $eff (the highest of its scout report, the batch plan and this record)."
    [ "$eff" = "$lvl" ] || echo "Lower than the scout or the plan says: only a new scout report can lower it."
    ;;

  stepup)
    id="${1:-}"; why="${2:-}"
    [ -n "$id" ] && [ -n "$why" ] || die 'usage: feature.sh stepup <id> "why (for example: FINDINGS after the second try)"'
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); step up a feature in progress"
    score stepup "$id" "$(oneline "$why")"; log_event feature_stepup "$id $why"
    echo "Stepped up $id. Implementer: $(model_line "$id" implementer)"
    echo "Reviewer: $(model_line "$id" reviewer)"
    ;;

  park)
    # Set a worktree feature aside (team mode); it holds no seat until: feature.sh start <id>.
    id="${1:-}"; why="${2:-}"
    [ -n "$id" ] && [ -n "$why" ] || die 'usage: feature.sh park <id> "why it is set aside"'
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); only a feature in progress can be parked"
    { team_on && has_wt "$id"; } || die "$id has no worktree of its own, so it cannot be parked: it stays in progress until it is done or rolled back (parking is for team mode, PARALLEL above 1)."
    park_feature "$id" "$why"
    echo "Parked $id: it holds no seat; its worktree, branch and records stay. Resume it: bash harness/bin/feature.sh start $id"
    ;;

  answer)
    id="${1:-}"; a="${2:-}"
    [ -n "$id" ] && [ -n "$a" ] || die 'usage: feature.sh answer <id> "the user'"'"'s answer"'
    question_open "$id" || die "$id has no open question"
    q="$(question_text "$id")"
    dec="$HARNESS_DIR/memory/decisions.md"
    [ -f "$dec" ] || printf '# Decisions\n\n' > "$dec"
    printf -- '- %s %s Q: %s A: %s\n' "$(today)" "$id" "$q" "$(oneline "$a")" >> "$dec"
    mkdir -p "$HARNESS_DIR/progress/archive"
    mv "$(question_file "$id")" "$HARNESS_DIR/progress/archive/question_${id}_$(date +%Y%m%d%H%M%S).md"
    log_event feature_answer "$id $a"
    score answer "$id" "$a"
    # An answer after an escalation resets the attempt count.
    [ "$(feature_state "$(feature_by_id "$id")")" = "in_progress" ] && score resume "$id" "after answer"
    echo "Answer recorded in harness/memory/decisions.md. $id can continue."
    ;;

  docs)
    id="${1:-}"; kind="${2:-}"; what="${3:-}"
    [ -n "$id" ] && [ -n "$what" ] && { [ "$kind" = "updated" ] || [ "$kind" = "none" ] || [ "$kind" = "batch" ]; } \
      || die 'usage: feature.sh docs <id> updated "architecture design specs/F003 ..." | none "why no document changes" | batch "documents left to the documentation pass"'
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); docs are recorded for the feature in progress"
    if [ "$kind" = "batch" ]; then
      # Shared documents several tasks touch are written once, by the documentation pass (batch.sh close).
      batch_lists "$id" || die "docs $id batch is for a task of the open batch; $id is not one. Update its documents now: feature.sh docs $id updated \"...\""
      names=""
      for name in $(printf '%s' "$what" | tr ',' ' '); do _docname "$name"; names="$names $REPLY"; done
      what="${names# }"
    fi
    if [ "$kind" = "updated" ]; then
      cp="$(checkpoint_of "$id")"; bad=""; how="git"; db="$(docbase_file "$id")"; fd="$(feature_dir "$id")"
      [ -f "$db" ] && how="baseline"
      # In a worktree: compare with where the branch meets the main branch (after a sync, other
      # features' doc changes do not count as this feature's).
      has_wt "$id" && { how="git"; cp="$(git -C "$fd" merge-base HEAD "$(start_branch "$id")" 2>/dev/null)"; }
      { [ "$how" = "git" ] && { ! git_ok || [ -z "$cp" ]; }; } && how="unchecked"
      for name in $(printf '%s' "$what" | tr ',' ' '); do
        name="${name%.md}"; name="${name#harness/docs/}"
        f="harness/docs/$name.md"
        [ -f "$fd/$f" ] || { bad="$bad\n  $f does not exist"; continue; }
        if [ "$how" = "baseline" ]; then
          base="$(tr -d '\r' < "$db" | awk -F '\t' -v p="$name.md" '$2 == p { print $1 }')"
          now_ck="$(tr -d '\r' < "$fd/$f" | cksum | cut -d ' ' -f 1)"
          [ -n "$base" ] && [ "$base" = "$now_ck" ] && bad="$bad\n  $f has not changed since $id started"
        elif [ "$how" = "git" ]; then
          ch="$(git -C "$fd" diff --name-only "$cp" -- "$f" 2>/dev/null)"
          # a document that did not exist at the checkpoint is new, so it changed
          git -C "$fd" cat-file -e "$cp:$f" 2>/dev/null || ch="new"
          [ -n "$ch" ] || bad="$bad\n  $f has not changed since $id started (git)"
        fi
      done
      [ -z "$bad" ] || die "$(printf "docs record refused:$bad")"
    fi
    [ "$kind" = "updated" ] && [ "${how:-}" = "unchecked" ] && what="$what [UNVERIFIED: no baseline or git checkpoint]"
    score docs "$id" "$kind $(oneline "$what")"
    log_event feature_docs "$id $kind $what"
    echo "Docs recorded for $id: $kind — $what"
    ;;

  rollback)
    # Return the project to the checkpoint taken by "start". Nothing is destroyed: the
    # feature's uncommitted work goes into a git stash, and commits are left for a person.
    id="${1:-}"; reason="${2:-}"; layer="${3:-}"
    [ -n "$id" ] && [ -n "$reason" ] && layer_ok "$layer" || die 'usage: feature.sh rollback <id> "why it is being abandoned" [harness|loop|graph]'
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"
    [ "$(feature_state "$l")" = "in_progress" ] || is_parked "$id" || die "$id is $(feature_state "$l"); only a feature in progress (or parked) can be rolled back"
    cp_sha="$(checkpoint_of "$id")"; cp_clean="$(checkpoint_clean "$id")"
    saved="files left as they are (no clean checkpoint was recorded)"
    if has_wt "$id" || { is_parked "$id" && git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$(wt_branch "$id")"; }; then
      # Parallel mode: the main folder was never touched. Keep the work on a renamed branch.
      if has_wt "$id"; then
        wt_commit "$id" "harness: $id rolled back — $(oneline "$reason")" || die "could not commit the worktree's work; nothing was changed. Ask the user."
        git -C "$PROJECT_DIR" worktree remove "$(wt_dir "$id")" \
          || die "git could not remove $(wt_dir "$id") (files it does not track?). Nothing else was changed; ask the user."
      fi
      keep="harness/rolled-back/$id-$(date +%Y%m%d%H%M%S)"
      git -C "$PROJECT_DIR" branch -m "$(wt_branch "$id")" "$keep"
      saved="work kept on branch $keep; the main folder was not touched"
    elif [ "$cp_clean" = "yes" ] && [ -n "$cp_sha" ]; then
      if [ -n "$(git_dirty_outside_harness)" ]; then
        label="harness-rollback $id $(now)"
        git -C "$PROJECT_DIR" stash push -u -q -m "$label" -- . ':(exclude)harness' \
          || die "git stash failed; nothing was changed. Ask the user."
        saved="uncommitted work saved in git stash \"$label\""
      else
        saved="no uncommitted work to save"
      fi
      if [ "$(git_head)" != "$cp_sha" ]; then
        echo "Commits were made since the checkpoint. They were NOT removed. A person can drop them with:"
        echo "  git reset --hard $cp_sha"
        saved="$saved; commits since checkpoint $(printf '%s' "$cp_sha" | cut -c1-8) left in place"
      fi
    fi
    set_status "$id" pending
    printf -- '- %s %s %s — ROLLED BACK: %s (%s)\n' "$(today)" "$id" "$(feature_title "$l")" \
      "$(oneline "$reason")" "$saved" >> "$HISTORY"
    mkdir -p "$HARNESS_DIR/progress/archive"
    for f in "$HARNESS_DIR/progress/impl_$id.md" "$HARNESS_DIR/progress/review_$id.md" "$(question_file "$id")" "$(dispute_file "$id")"; do
      [ -f "$f" ] && mv "$f" "$HARNESS_DIR/progress/archive/$(basename "$f" .md)_rolled_back_$(date +%Y%m%d%H%M%S).md"
    done
    for r in $(added_roles); do f="$(role_report "$r" "$id")"; [ -f "$f" ] && mv "$f" "$HARNESS_DIR/progress/archive/$(basename "$f" .md)_rolled_back_$(date +%Y%m%d%H%M%S).md"; done
    finish_state "$id"
    log_event feature_rollback "$id $(feature_title "$l") — $reason"
    score rollback "$id" "${layer:+layer=$layer }$reason"
    printf '%s rollback\n' "$id" > "$LESSON_DUE"
    echo "Rolled back $id: $saved. It is pending again."
    echo "A lesson is now due: no feature can start until one is recorded."
    echo '  bash harness/bin/learn.sh "what failed and what to try instead"'
    ;;

  roles)
    # Which added roles this feature needs. Without arguments: show the record and each report.
    id="${1:-}"; [ -n "$id" ] || die 'usage: feature.sh roles <id> [role ...] | none "why"'
    shift
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"
    if [ $# -eq 0 ]; then
      rec="$(last_of "$id" roles | cut -f 2)"
      echo "Added roles: $(added_roles | tr '\n' ' ')"
      echo "Always required: $(always_roles | tr '\n' ' ')"
      m="$(path_roles "$id" | tr '\n' ' ')"; echo "Matched by changed paths: ${m:-(none)}"
      echo "Record for $id: ${rec:-(none yet)}"
      _lean "$id"
      [ "$LEAN" = light ] && echo "Documents and styles only: no security-reviewer or test-reviewer pass is needed"
      for r in $(required_roles "$id"); do echo "  $r: $(role_state "$id" "$r")"; done
      exit 0
    fi
    parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); record roles for the feature in progress"
    if [ "$1" = "none" ]; then
      why="${2:-}"; [ -n "$why" ] || die 'usage: feature.sh roles <id> none "why no added role applies"'
      _lean "$id"
      a="$(owed_roles "$id" always | tr '\n' ' ')"
      [ -z "$a" ] || echo "Note: these roles are always required and still apply: $a"
      miss="$(owed_roles "$id" paths | tr '\n' ' ')"; miss="${miss% }"   # not unlisted_roles: that reads the record being replaced
      # The record covers the roles that match now; done asks again when later changes match another one.
      score roles "$id" "none: $(oneline "$why")${miss:+ [covers: $miss ]}"; log_event roles "$id none"
      echo "Roles record for $id: none ($why)."
      [ -z "$miss" ] || echo "Note: the changed files match the paths of $miss; the reason above must cover that."
      exit 0
    fi
    names=""
    for r in "$@"; do
      case "$ROLES_CORE" in *" $r "*) die "$r is a core role; list only added roles (see harness/roles/index.md)";; esac
      [ -f "$HARNESS_DIR/roles/$r.md" ] || die "no role $r (harness/roles/$r.md). Added roles: $(added_roles | tr '\n' ' ')"
      names="$names $r"
    done
    score roles "$id" "${names# }"; log_event roles "$id${names}"
    echo "Roles record for $id:${names}. Each must write harness/progress/<role>_$id.md ending with \"Verdict: PASS\" before done."
    _lean "$id"; miss="$(unlisted_roles "$id")"
    [ -z "$miss" ] || echo "Note: the changed files also match the paths of $miss; done refuses until they are recorded: bash harness/bin/feature.sh roles $id${names} $miss   or   roles $id none \"why none applies\""
    ;;

  arbitrate)
    # A disagreement between agents. Technical ones go to the arbiter; all others to the user.
    id="${1:-}"; kind="${2:-}"; q="${3:-}"
    [ -n "$id" ] && [ -n "$kind" ] && [ -n "$q" ] || die "usage: feature.sh arbitrate <id> <kind> \"the question, with side A and side B\"   kinds: $DISPUTE_KINDS"
    case " $DISPUTE_KINDS " in *" $kind "*) ;; *) die "unknown kind '$kind' (one of: $DISPUTE_KINDS)";; esac
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); disputes are for the feature in progress"
    [ "$(dispute_status "$id")" = "open" ] && die "a dispute on $id is already open; the arbiter rules on it first (then: feature.sh ruling $id)"
    question_open "$id" && die "$id already waits on the user: $(question_text "$id")"
    n="$( [ -f "$SCORES" ] && tr -d '\r' < "$SCORES" | awk -F '\t' -v id="$id" '$3 == id { if ($2 == "start") n = 0; else if ($2 == "dispute") n++ } END { print n + 0 }' || echo 0)"
    q1="$(oneline "$q")"
    why=""
    [ "$kind" = "technical" ] || why="a $kind question is decided by the user"
    [ -n "$why" ] || [ "$ARBITER" = "yes" ] || why="ARBITER=\"no\""
    [ -n "$why" ] || [ "$n" -lt "$MAX_ARBITRATIONS" ] || why="$n arbitration(s) already on $id (MAX_ARBITRATIONS=$MAX_ARBITRATIONS)"
    if [ -n "$why" ]; then
      ask_user "$id" "Agents disagree ($kind): $q1" loop
      score dispute_user "$id" "$kind: $q1"; log_event dispute "$id to the user: $why"
      echo "Sent to the user ($why). $id waits for: bash harness/bin/feature.sh answer $id \"...\""
      exit 0
    fi
    old="$(dispute_file "$id")"; [ -f "$old" ] && mkdir -p "$HARNESS_DIR/progress/archive" && mv "$old" "$HARNESS_DIR/progress/archive/dispute_${id}_$(date +%Y%m%d%H%M%S).md"
    { printf '# Dispute for the arbiter\n\nFeature: %s — %s\nOpened: %s\nKind: %s\nQuestion: %s\nStatus: open\n\n' \
        "$id" "$(feature_title "$l")" "$(today)" "$kind" "$q1"
      printf '<!-- The arbiter (harness/roles/arbiter.md) writes below:\n'
      printf 'Ruling: A | B | ESCALATE\nEvidence: file:line, a test name, or the rule (document and section) that decides it\nReasons: ... -->\n\n'
    } > "$(dispute_file "$id")"
    score dispute "$id" "$kind: $q1"; log_event dispute "$id to the arbiter"
    echo "Dispute recorded: harness/progress/dispute_$id.md. Run the arbiter on it (in Claude Code: the arbiter sub-agent), then: bash harness/bin/feature.sh ruling $id"
    ;;

  ruling)
    # Reads the arbiter's ruling. A or B with evidence is recorded; anything else goes to the user.
    id="${1:-}"; [ -n "$id" ] || die "usage: feature.sh ruling <id>"
    f="$(dispute_file "$id")"
    [ "$(dispute_status "$id")" = "open" ] || die "no open dispute on $id"
    body="$(tr -d '\r' < "$f" | sed '/^<!--/,/-->$/d')"
    r="$(printf '%s\n' "$body" | sed -nE 's/^[*_ ]*Ruling:[*_ ]*[[:space:]]*(A|B|ESCALATE)([^A-Za-z].*)?$/\1/p' | tail -n 1)"
    ev="$(printf '%s\n' "$body" | sed -nE 's/^[*_ ]*Evidence:[*_ ]*[[:space:]]*(.*)$/\1/p' | tail -n 1)"
    [ -n "$r" ] || die "the arbiter has not ruled yet: harness/progress/dispute_$id.md needs a line \"Ruling: A\", \"Ruling: B\" or \"Ruling: ESCALATE\""
    q="$(tr -d '\r' < "$f" | sed -n 's/^Question: //p' | head -n 1)"
    # Format check only: the evidence must point at something (file:line, a .md rule, or a test).
    evok="no"; printf '%s' "$ev" | grep -qE '[A-Za-z0-9_./-]+:[0-9]+|\.md|[Tt]est' && evok="yes"
    if [ "$r" = "ESCALATE" ] || [ "$evok" = "no" ]; then
      set_dispute_status "$id" escalated
      reason="the arbiter escalated"; [ "$r" = "ESCALATE" ] || reason="the ruling cites no evidence (file:line, a .md rule or a test)"
      ask_user "$id" "Agents disagree: $q (arbiter: $reason; see progress/dispute_$id.md)" loop
      score ruling "$id" "escalated: $reason"; log_event ruling "$id escalated"
      echo "Escalated to the user ($reason). $id waits for: bash harness/bin/feature.sh answer $id \"...\""
      exit 0
    fi
    set_dispute_status "$id" "ruled $r"
    dec="$HARNESS_DIR/memory/decisions.md"
    [ -f "$dec" ] || printf '# Decisions\n\n' > "$dec"
    printf -- '- %s %s AI ruling (arbiter, %s): %s -> %s. Evidence: %s. (The user can overturn it: tell the leader.)\n' \
      "$(today)" "$id" "$ARBITER_MODEL" "$q" "$r" "$(oneline "$ev" | sed 's/[.]*$//')" >> "$dec"
    score ruling "$id" "$r"; log_event ruling "$id $r"
    echo "Ruling $r recorded in harness/memory/decisions.md. A role whose finding was ruled against runs again with the ruling and writes a new report."
    ;;

  review)
    # The reviewer records its verdict here, so it is counted and the REJECT gate works.
    id="${1:-}"; verdict="$(printf '%s' "${2:-}" | tr '[:lower:]' '[:upper:]')"; reasons="${3:-}"; layer="${4:-}"
    [ -n "$id" ] && [ -n "$reasons" ] && { [ "$verdict" = "APPROVE" ] || [ "$verdict" = "REJECT" ]; } && layer_ok "$layer" \
      || die "$REVIEW_USAGE"
    if [ "$PRE_REVIEW" = "yes" ]; then
      for r in ${id//,/ }; do
        ready_ok "$r" || die "$r is not ready for a review ($REPLY). Run the mechanical checks first, without a reviewer: bash harness/bin/feature.sh ready $r"
      done
    fi
    case "$id" in *,*) combined_review "$id" "$verdict" "$reasons"; exit 0;; esac
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); only an in_progress feature can be reviewed"
    # 1.7.0: the time from the implementer's report to this verdict (a gap between two files, not the reviewer's own time).
    if [ -f "$HARNESS_DIR/progress/impl_$id.md" ]; then
      ie="$(file_epoch "$HARNESS_DIR/progress/impl_$id.md")"; ne="${EPOCHSECONDS:-$(date +%s)}"
      [ -n "$ie" ] && [ "$ne" -ge "$ie" ] 2>/dev/null && { rv=0; [ "$verdict" = APPROVE ] || rv=1; timing review_gap "$id" $(( ne - ie )) 0 "$rv"; }
    fi
    write_review "$id" "$l" "$verdict" "$reasons"
    if [ "$verdict" = "APPROVE" ]; then
      score approve "$id"; log_event review_approve "$id"
      echo "APPROVE recorded for $id. The leader can now run: bash harness/bin/feature.sh done $id \"summary\""
    else
      score reject "$id" "${layer:+layer=$layer }$reasons"; log_event review_reject "$id $reasons"
      printf '%s REJECT\n' "$id" > "$LESSON_DUE"
      n="$(rejects_since_start "$id")"
      echo "REJECT recorded for $id (reject $n since it started). A lesson is due before it can be done."
      if [ "$n" -ge 2 ]; then echo "Second REJECT: the protocol says roll back: bash harness/bin/feature.sh rollback $id \"reason\""; fi
    fi
    ;;

  done)
    id="${1:-}"; summary="${2:-}"
    [ -n "$id" ] && [ -n "$summary" ] || die 'usage: feature.sh done <id> "one-line summary"'
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l"); only an in_progress feature can be finished"

    question_open "$id" && refuse "$id" "$id waits on the user: $(question_text "$id"). Record the answer first."
    [ "$(dispute_status "$id")" = "open" ] && refuse "$id" "a dispute on $id is open: the arbiter rules on harness/progress/dispute_$id.md, then: bash harness/bin/feature.sh ruling $id"
    due="$(lesson_due)"
    [ -z "$due" ] || refuse "$id" "a lesson is due ($due). Record it first: bash harness/bin/learn.sh \"...\""
    inbatch="no"
    if team_on; then
      batch_lists "$id" && inbatch="yes"
      _eff_risk "$id"
      if [ "$REPLY" = "high" ]; then
        others=""; for o in $(in_progress_ids); do [ "$o" != "$id" ] && _risk_conflict "$id" "$o" && others="$others $o"; done
        [ -z "$others" ] || refuse "$id" "$id is high risk: it is finished alone (only low-risk tasks may run beside it). Finish or park$others first (bash harness/bin/feature.sh park <id> \"why\"), then done again."
      fi
    fi
    # Final check mode: a low or medium risk task of the open batch, made from the open integration branch,
    # is merged there without an APPROVE; the final check (batch.sh final) reviews it before the user's branch moves.
    fcheck="no"
    if [ "$inbatch" = "yes" ] && final_mode && has_wt "$id" && int_open; then
      ib="$(int_branch)"
      if [ -n "$ib" ] && [ "$(start_branch "$id")" = "$ib" ]; then
        _review_risk "$id"; [ "$REPLY" = high ] || fcheck="yes"
      fi
    fi

    if [ "$REQUIRE_REVIEW" = "yes" ] && [ "$fcheck" = "yes" ]; then
      # No APPROVE needed while nothing was rejected; after a REJECT a newer APPROVE of this task alone is.
      if [ "$(rejects_since_start "$id")" -gt 0 ]; then
        v="$(last_of "$id" approve reject)"; how="${v#*$'\t'}"; v="${v%%$'\t'*}"
        [ "$v" = "approve" ] || refuse "$id" "the last review of $id is REJECT. Fix the reasons, then the reviewer reviews again: bash harness/bin/feature.sh review $id APPROVE|REJECT \"reasons\""
        case "$how" in combined:*) refuse "$id" "$id was rejected, and only a combined review approved it since: it needs a review of its own: bash harness/bin/feature.sh review $id APPROVE|REJECT \"reasons\"";; esac
      fi
    elif [ "$REQUIRE_REVIEW" = "yes" ]; then
      v="$(last_of "$id" approve reject)"; how="${v#*$'\t'}"; v="${v%%$'\t'*}"
      [ -n "$v" ] || refuse "$id" "no review recorded. The reviewer runs: bash harness/bin/feature.sh review $id APPROVE|REJECT \"reasons\""
      [ "$v" = "approve" ] || refuse "$id" "the last review of $id is REJECT. Fix the reasons, then the reviewer reviews again."
      case "$how" in combined:*)
        # A combined approval is worth less than a review of its own: any doubt asks for one.
        own="it needs a review of its own: bash harness/bin/feature.sh review $id APPROVE|REJECT \"reasons\""
        review_lean || refuse "$id" "$id was approved in a combined review, and REVIEW_GRANULARITY asks for one review per task now: $own"
        _md_get "$HARNESS_DIR/progress/review_$id.md" "" "Combined review of batch" field; b="$REPLY"
        { team_on && batch_lists "$id" && [ "$b" = "$BREC_ID" ]; } \
          || refuse "$id" "$id was approved in a combined review of a batch it is no longer in: $own"
        [ ! "$HARNESS_DIR/progress/impl_$id.md" -nt "$HARNESS_DIR/progress/review_$id.md" ] \
          || refuse "$id" "$id was changed after its combined approval (impl_$id.md is newer): the reviewer looks at it again: bash harness/bin/feature.sh review $id APPROVE|REJECT \"reasons\""
        _review_risk "$id"
        [ "$REPLY" != high ] || refuse "$id" "$id was approved in a combined review and is high risk now: $own";;
      esac
    fi
    docrec=""
    if [ "$REQUIRE_DOCS" = "yes" ]; then
      docrec="$(last_of "$id" docs | cut -f 2)"
      # Documents left to a documentation pass need the task in an open batch: its close checks them.
      case "$docrec" in batch\ *) batch_lists "$id" || refuse "$id" "$id left ${docrec#batch } to the documentation pass of a batch it is no longer in (it was parked). Update them now and record it: bash harness/bin/feature.sh docs $id updated \"...\"   or   docs $id none \"why nothing changed\"";; esac
      [ -n "$docrec" ] || refuse "$id" "no docs record. Update the documents this feature changed (architecture, infrastructure, design, domain, specs ...), then: bash harness/bin/feature.sh docs $id updated \"architecture ...\"   or   docs $id none \"why nothing changed\""
    fi
    if [ "$REQUIRE_ROLES" = "yes" ] && [ -n "$(added_roles)" ]; then
      optional=""; al=" $(always_roles | tr '\n' ' ') "
      # Roles with paths: (matched below) or required: release do not need a decision on every feature.
      for r in $(added_roles); do
        case "$al" in *" $r "*) continue;; esac
        [ -n "$(role_field "$r" paths)" ] || [ "$(role_field "$r" required)" = "release" ] || optional="$optional $r"
      done
      rolerec="$(last_of "$id" roles | cut -f 2)"
      [ -n "$rolerec" ] || [ -z "$optional" ] || refuse "$id" "no roles record. Decide which added roles this feature needs (harness/roles/index.md, by trigger): bash harness/bin/feature.sh roles $id security-reviewer ...   or   roles $id none \"why none applies\""
      _lean "$id"; miss="$(unlisted_roles "$id")"
      case "$rolerec" in none:*)
        covered=""; case "$rolerec" in *" [covers: "*) covered=" ${rolerec##* \[covers: }";; esac
        new=""; for r in $miss; do case "$covered" in *" $r "*) ;; *) new="$new $r";; esac; done
        [ -z "$new" ] || refuse "$id" "since the roles record 'none', $id changed files that match the paths of:$new. Decide again: bash harness/bin/feature.sh roles $id$new   or   roles $id none \"why none applies\"";;
      *)
        [ -z "$miss" ] || refuse "$id" "the files $id changed match the paths of role(s) not in its roles record: $miss. Add them: bash harness/bin/feature.sh roles $id ${rolerec:+$rolerec }$miss   or   roles $id none \"why none applies\"";;
      esac
      for r in $(required_roles "$id"); do
        s="$(role_state "$id" "$r")"
        [ "$s" = "PASS" ] || refuse "$id" "role $r: $s"
      done
    fi
    # ownrev: a high-risk task that passed every check of its own above: its own APPROVE (not a combined one),
    # every required role PASS, and the security-reviewer required with a PASS report of its own (not the
    # batch's combined one). Recorded in progress/int_own at the merge; anything less needs the final check.
    ownrev="no"
    if [ "$fcheck" = "no" ] && [ "$REQUIRE_REVIEW" = "yes" ] && [ "$REQUIRE_ROLES" = "yes" ] && team_on; then
      _review_risk "$id"
      if [ "$REPLY" = high ]; then
        v="$(last_of "$id" approve reject)"; how="${v#*$'\t'}"; v="${v%%$'\t'*}"
        case "$how" in combined:*) v="";; esac
        sf="$(role_report security-reviewer "$id")"
        [ "$v" = approve ] && required_roles "$id" | grep -qxF security-reviewer \
          && [ -f "$sf" ] && [ "$(report_verdict "$sf")" = PASS ] && ownrev="yes"
      fi
    fi

    wt=""; tested=""
    if has_wt "$id"; then
      wt="$(wt_dir "$id")"
      [ -z "$(git -C "$wt" diff --name-only --diff-filter=U 2>/dev/null)" ] && ! git -C "$wt" rev-parse -q --verify MERGE_HEAD >/dev/null \
        || refuse "$id" "$wt has an unfinished merge. Resolve the conflicts, commit there, then check and review again."
      [ "$fcheck" != "yes" ] && [ "$(last_kind "$id" approve reject sync_conflict)" = "sync_conflict" ] \
        && refuse "$id" "a sync of $id had conflicts after its last review. The reviewer reviews again: bash harness/bin/feature.sh review $id APPROVE|REJECT \"...\""
      stray="$(git -C "$wt" status --porcelain -- $STATE_PATHS 2>/dev/null)"
      [ -z "$stray" ] || refuse "$id" "harness state was written inside the worktree ($wt):$(printf '\n%s' "$stray"). Reports and state belong in $HARNESS_DIR; move them there and undo them in the worktree."
      mb="$(git -C "$wt" merge-base HEAD "$(start_branch "$id")" 2>/dev/null)"
      touched="$(git -C "$wt" diff --name-only "$mb" HEAD -- $STATE_PATHS 2>/dev/null)"
      [ -z "$touched" ] || refuse "$id" "branch $(wt_branch "$id") changes harness state files ($(printf '%s' "$touched" | tr '\n' ' ')); only the scripts in the main folder may change them."
      touched="$(git -C "$wt" diff --name-only "$mb" HEAD -- "$CHECKS_REL" "$GCHECKS_REL" 2>/dev/null; git -C "$wt" status --porcelain -- "$CHECKS_REL" "$GCHECKS_REL" 2>/dev/null)"
      if [ -n "$touched" ]; then
        case "$touched" in *"$GCHECKS_REL"*) touched="$GCHECKS_REL";; *) touched="$CHECKS_REL";; esac
        refuse "$id" "$touched changed on $id's branch: $CHECKS_MSG"
      fi
      wt_commit "$id" "$id: $(oneline "$summary")" || refuse "$id" "could not commit the work in $wt"
      tested="$(git -C "$wt" rev-parse HEAD)"
      if [ "$inbatch" = "yes" ]; then
        # The fence: a batch task changes only the paths its plan section lists.
        batch_unchanged || refuse "$id" "harness/progress/batch.md changed after its check. Check it again: bash harness/bin/batch.sh check"
        _md_get "$BATCH" "$id" Fence list; fence="$REPLY"; outside=""
        bf="$(branch_files "$id")"; [ -n "$bf" ] && bf="$bf$NL"
        while [ -n "$bf" ]; do
          f="${bf%%"$NL"*}"; bf="${bf#*"$NL"}"; [ -n "$f" ] || continue
          r="$fence"; cov="no"
          while [ -n "$r" ]; do e="${r%%"$NL"*}"; r="${r#*"$NL"}"; covers "$e" "$f" && { cov="yes"; break; }; done
          [ "$cov" = "yes" ] || outside="$outside$NL  $f"
        done
        [ -z "$outside" ] || refuse "$id" "branch $(wt_branch "$id") changes files outside its fence (harness/progress/batch.md):$outside${NL}Undo those changes in $wt, or add the paths to its Fence and run bash harness/bin/batch.sh check (it checks them against the other tasks); then done again."
      fi
    fi

    if [ -f "$HARNESS_DIR/progress/checksbase_$id" ]; then
      # The main folder's files are the ones that run: the approved checks are as they were at start, unless the user approved one since.
      checks_unchanged "$id" || refuse "$id" "$REPLY changed while $id was in progress: $CHECKS_MSG"
    fi

    note=""
    if [ -z "$TEST_COMMAND" ]; then
      refuse "$id" "no test command. Set TEST_COMMAND in harness/config.sh; a feature cannot be done without proof."
    elif [ "$KNOWN_RED" = "yes" ]; then
      note=" [UNVERIFIED: KNOWN_RED=yes, tests not required]"
    else
      slot_note
      out="$(HX_TK=done HX_TID="$id" run_tests "$(feature_dir "$id")" 2>&1)"; rc=$?
      if no_slot "$out" "$rc"; then   # before refuse and record_attempt: nothing is scored
        printf '%s\n' "$out" | tail -n 3; echo "$id stays in progress; nothing was recorded. Run done again."; exit 75
      fi
      if [ $rc -ne 0 ]; then
        printf '%s\n' "$out" | tail -n 40
        record_attempt "$id" "$out" "$rc"
        refuse "$id" "tests fail ($TEST_COMMAND, exit $rc). $id stays in_progress."
      fi
    fi
    # The automatic checks the user approved (harness/checks.tsv, global-checks.tsv): a failure counts like failing tests.
    ck="$(HX_TID="$id" run_checks "$(feature_dir "$id")" 2>&1)"; rc=$?
    if [ $rc -ne 0 ]; then
      printf '%s\n' "$ck" | tail -n 40
      record_attempt "$id" "$ck" "$rc"
      cl="$(printf '%s\n' "$ck" | tail -n 1)"
      refuse "$id" "an approved check fails (${cl:-exit $rc}; harness/checks.tsv, global-checks.tsv). $id stays in_progress."
    fi

    state_lock
    merged=""
    ib=""; [ -n "$wt" ] && int_open && ib="$(int_branch)"
    if [ -n "$wt" ] && [ -n "$ib" ] && [ "$(start_branch "$id")" = "$ib" ]; then
      # Final check mode: the task was made from the integration branch, so it is merged there (in its own
      # folder), never into the user's branch; that moves only at batch.sh close --pr, after the final check.
      idir="$(int_dir)"
      [ "$(git -C "$wt" rev-parse HEAD)" = "$tested" ] || refuse "$id" "the branch changed while the tests ran; run done again."
      [ "$(git -C "$idir" symbolic-ref --short -q HEAD 2>/dev/null)" = "$ib" ] \
        || refuse "$id" "the integration folder $idir is not on branch $ib. Nothing was merged; ask the user (bash harness/bin/doctor.sh)."
      ih="$(git -C "$idir" rev-parse --verify -q HEAD)" && git -C "$idir" merge-base --is-ancestor "$ih" "$tested" \
        || refuse "$id" "the integration branch $ib has moved on since $id started (another task was merged, or a fix was committed). Bring it in, then test again: bash harness/bin/feature.sh sync $id"
      git -C "$idir" merge --ff-only -q "$tested" 2>/dev/null \
        || refuse "$id" "fast-forward of the integration branch $ib failed: uncommitted changes in $idir touch files this feature changed. Commit or move them (a fix: bash harness/bin/batch.sh fixed <n>), then: done again."
      # The final check covers every task merged here, in a batch or not.
      grep -qxF "$id" "$HARNESS_DIR/progress/int_done" 2>/dev/null || printf '%s\n' "$id" >> "$HARNESS_DIR/progress/int_done"
      # 1.6.0: what was proved here. The integration HEAD is now exactly the commit the tests ran on.
      # int_own: id TAB the integration HEAD before TAB after this merge, so close --pr can see that no
      # commit outside these merges (a sync, a fix, a commit made by hand) is on the branch.
      if [ "$ownrev" = "yes" ]; then int_own_has "$id" || printf '%s\t%s\t%s\n' "$id" "$ih" "$tested" >> "$INTOWN"; fi
      if [ "$KNOWN_RED" != "yes" ]; then test_sum; printf '%s\t%s\n' "$tested" "$REPLY" > "$INTTESTED"; else rm -f "$INTTESTED"; fi
      merged=" Merged into the integration branch $ib at $(printf '%s' "$tested" | cut -c1-8); $(main_branch) moves after the final check (bash harness/bin/batch.sh close --pr)."
      if git -C "$PROJECT_DIR" worktree remove "$wt" 2>/dev/null; then
        git -C "$idir" branch -q -d "$(wt_branch "$id")" 2>/dev/null || true   # merged into the integration branch, not HEAD of main
      else
        merged="$merged Worktree $wt was left in place (untracked files); remove it when done: git worktree remove \"$wt\""
      fi
    elif [ -n "$wt" ]; then
      # Main only ever gets the exact commit that was tested, by fast-forward.
      [ "$(git -C "$wt" rev-parse HEAD)" = "$tested" ] || refuse "$id" "the branch changed while the tests ran; run done again."
      [ "$(main_branch)" = "$(start_branch "$id")" ] || refuse "$id" "the main folder is on branch '$(main_branch)', but $id started from '$(start_branch "$id")'. Switch back first (the user decides)."
      git -C "$PROJECT_DIR" merge-base --is-ancestor "$(git_head)" "$tested" \
        || refuse "$id" "$(main_branch) has moved on since $id started (another feature was merged). Bring it in, then test again: bash harness/bin/feature.sh sync $id"
      git -C "$PROJECT_DIR" merge --ff-only -q "$tested" 2>/dev/null \
        || refuse "$id" "fast-forward of $(main_branch) failed: uncommitted changes in the main folder touch files this feature changed. The user commits or moves them, then: done again."
      merged=" Merged into $(main_branch) at $(printf '%s' "$tested" | cut -c1-8)."
      if git -C "$PROJECT_DIR" worktree remove "$wt" 2>/dev/null; then
        git -C "$PROJECT_DIR" branch -q -d "$(wt_branch "$id")" 2>/dev/null || true
      else
        merged="$merged Worktree $wt was left in place (untracked files); remove it when done: git worktree remove \"$wt\""
      fi
    fi
    set_status "$id" done
    if [ "$inbatch" = "yes" ]; then   # batch.sh close: the commit the tests ran on; the documenter's report must be newer
      if [ -n "$tested" ] && [ "$KNOWN_RED" != "yes" ]; then printf '%s\n' "$tested" > "$BATCHDONE"
      else : > "$BATCHDONE"; touch "$BATCHDONE"; fi
    fi
    printf -- '- %s %s %s — %s%s\n' "$(today)" "$id" "$(feature_title "$l")" "$(oneline "$summary")" "$note" >> "$HISTORY"
    # The living list of what the system does: one line per finished feature.
    if [ -f "$REQS" ]; then
      printf -- '- %s | %s | %s | %s | docs: %s\n' "$id" "$(today)" "$(feature_title "$l")" \
        "$(feature_criteria "$l")" "${docrec:-not recorded}" >> "$REQS"
    fi
    mkdir -p "$HARNESS_DIR/progress/archive"
    for f in "$HARNESS_DIR/progress/impl_$id.md" "$HARNESS_DIR/progress/review_$id.md"; do
      [ -f "$f" ] && mv "$f" "$HARNESS_DIR/progress/archive/"
    done
    for r in $(added_roles); do f="$(role_report "$r" "$id")"; [ -f "$f" ] && mv "$f" "$HARNESS_DIR/progress/archive/"; done
    f="$(dispute_file "$id")"; [ -f "$f" ] && mv "$f" "$HARNESS_DIR/progress/archive/"
    finish_state "$id"
    log_event feature_done "$id $(feature_title "$l") — $summary"
    score done "$id"
    echo "Done $id. Added to harness/docs/requirements.md.$merged"
    [ "$fcheck" = "yes" ] && echo "No code review at done for $id (low or medium risk): the final check covers it before the pull request (bash harness/bin/batch.sh final)."
    echo "Before you stop:"
    echo '  - anything that surprised you or cost time:  bash harness/bin/learn.sh "..."'
    echo '  - a requirement every new app should consider:  bash harness/bin/catalog.sh add "..."'
    ;;

  usage)
    # Tokens as the AI tool showed them for this feature; a tool that shows none: record nothing ("not reported").
    uusage='usage: feature.sh usage <id> --tokens N [--note "tool"]   (N: digits only, as the AI tool showed it)'
    id="${1:-}"; [ -n "$id" ] || die "$uusage"; shift
    n=""; unote=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --tokens) [ $# -ge 2 ] || die "$uusage"; n="$2"; shift 2;;
        --note) [ $# -ge 2 ] || die "$uusage"; unote="$(oneline "$2")"; shift 2;;
        *) die "$uusage";;
      esac
    done
    case "$n" in ""|*[!0-9]*) die "$uusage";; esac
    [ "${#n}" -le 15 ] || die "--tokens $n is too large (at most 15 digits)"
    n="$(printf '%s' "$n" | sed -E 's/^0+([0-9])/\1/')"
    [ -n "$(feature_by_id "$id")" ] || die "no feature $id"
    score usage "$id" "tokens=$n"; log_event usage "$id tokens=$n${unote:+ tool=$unote}"
    echo "Recorded $n tokens for $id${unote:+ ($unote)}. A report: bash harness/bin/score.sh --batches"
    ;;

  where)
    id="${1:-}"; [ -n "$id" ] || die "usage: feature.sh where <id>"
    [ -n "$(feature_by_id "$id")" ] || die "no feature $id"
    native() { if [ -n "${HX_IN_WSL:-}" ]; then _hx_win "$1"; echo "${REPLY//\//\\}"; elif command -v cygpath >/dev/null 2>&1; then cygpath -w "$1"; else echo "$1"; fi; }
    echo "code: $(feature_dir "$id")"
    has_wt "$id" && echo "branch: $(wt_branch "$id")"
    echo "reports: $HARNESS_DIR/progress/"
    { [ -n "${HX_IN_WSL:-}" ] || command -v cygpath >/dev/null 2>&1; } && { echo "code (Windows): $(native "$(feature_dir "$id")")"; echo "reports (Windows): $(native "$HARNESS_DIR/progress")\\"; }
    ;;

  sync)
    # Bring the main branch into a feature's worktree (after another feature was merged).
    id="${1:-}"; [ -n "$id" ] || die "usage: feature.sh sync <id>"
    l="$(feature_by_id "$id")"; [ -n "$l" ] || die "no feature $id"; parked_die "$id"
    [ "$(feature_state "$l")" = "in_progress" ] || die "$id is $(feature_state "$l")"
    has_wt "$id" || die "$id has no worktree; sync is for features started with PARALLEL > 1"
    wt="$(wt_dir "$id")"
    git -C "$wt" rev-parse -q --verify MERGE_HEAD >/dev/null && die "$wt is already in the middle of a merge: resolve and commit it first"
    wt_commit "$id" "$id: work before sync" || die "could not commit the work in $wt"
    if hx_git -C "$wt" merge --no-edit -q "$(start_branch "$id")" >/dev/null 2>&1; then
      score sync "$id" "clean"; log_event feature_sync "$id clean"
      echo "Synced $id with $(start_branch "$id") (no conflicts). Run the tests again: bash harness/bin/feature.sh check $id"
    else
      score sync_conflict "$id" "$(git -C "$wt" diff --name-only --diff-filter=U | tr '\n' ' ')"; log_event feature_sync "$id conflict"
      echo "Conflicts in $wt:"; git -C "$wt" diff --name-only --diff-filter=U | sed 's/^/  /'
      echo "The implementer resolves them there and commits (git -C \"$wt\" commit), runs check, and the reviewer reviews again."
      exit 1
    fi
    ;;

  *) die "unknown command '$cmd' (list | next | add | start | where | check | ready | test | serial | ask | answer | docs | roles | model | risk | stepup | park | arbitrate | ruling | review | sync | done | usage | rollback)";;
esac
