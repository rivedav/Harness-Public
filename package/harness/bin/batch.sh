#!/usr/bin/env bash
# harness/bin/batch.sh — team mode (PARALLEL above 1): run features side by side without collisions.
#   batch.sh                  what is open, parked and ready, and the next step
#   batch.sh scouts [id ...]  ready features that need a scout report, with the scout's model
#   batch.sh plan [--no-scout] write harness/progress/batch.md from the scout reports or pre-scoped specs
#                             (--no-scout: features with neither join too; the leader writes their fences)
#   batch.sh check            refuse the plan unless every collision rule holds; then record it
#   batch.sh review           who reviews what in the open batch, and the joint test run
#   batch.sh docs             everything the documenter reads: the open batch and the closed ones still due
#   batch.sh close [--pr]     commit the docs, archive the plan. After the documentation pass; with
#                             DOC_PASS_MODE="per_pr" the pass is only due before the pull request (--pr)
# Final check (REVIEW_GRANULARITY="final_check", team mode): merged work waits on an integration branch
# (.worktrees/_pr) until one reviewer has compared every acceptance criterion with the code and tests.
#   batch.sh final            what the final check covers and its report format (changes nothing)
#   batch.sh fix <crit> "..." record a finding (crit F001.2 = the 2nd criterion of F001)
#   batch.sh fixed <n>        commit the builder's fix of finding n in .worktrees/_pr
#   batch.sh refix <n>        what the reviewer re-checks for finding n: the finding, the fix diff, its tests
#   batch.sh accept <crit> "reason"   the USER accepts a difference (never the AI unasked)
#   batch.sh sync             bring your branch into the integration branch
#   batch.sh cleanup          remove an integration branch that is merged but could not be removed by close --pr
#   close --pr then runs the tests once (not again on the very commit feature.sh done tested), fast-forwards your
#   branch and removes the integration branch. Tasks that are all high risk, each reviewed on its own, need no report.
# The leader reads harness/roles/leader.md ("Team mode") for the whole cycle.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)
. "$(dirname "${BASH_SOURCE[0]}")/teamlib.sh"

die() { echo "batch.sh: $1" >&2; exit 1; }
cmd="${1:-status}"; [ $# -gt 0 ] && shift
msg="$(features_valid)" || die "$msg"
due_only="no"; case "$cmd" in docs|close) [ -s "$DOCSDUE" ] && due_only="yes";; esac   # a pass still due can finish after team mode was turned off
if ! team_on && [ "$due_only" = "no" ]; then
  [ "$cmd" = "status" ] && { echo "Team mode is off (PARALLEL=$PARALLEL in harness/config.sh): features run one at a time with feature.sh."; exit 0; }
  die "team mode is off (PARALLEL=$PARALLEL in harness/config.sh). Features run one at a time with feature.sh."
fi
case "$cmd" in plan|check|close|accept|fix|fixed|sync|cleanup) state_lock;; esac
# The final check (helpers in teamlib.sh). Without final_mode everything below behaves as before.
FINAL_ON="no"; type final_mode >/dev/null 2>&1 && final_mode && FINAL_ON="yes"
_need() { local f; for f in "$@"; do type "$f" >/dev/null 2>&1 || die "the harness lacks $f (harness/bin/teamlib.sh or lib.sh): update the harness, then try again."; done; }
final_only() { [ "$FINAL_ON" = "yes" ] || die "batch.sh $cmd is part of the final check, which is off (REVIEW_GRANULARITY=\"$REVIEW_GRANULARITY\" in harness/config.sh; it needs \"final_check\" and team mode)."; }
perpr() { docs_per_pr || [ "$FINAL_ON" = "yes" ]; }   # the final check implies one documentation pass per pull request
# _int_load — IB IBASE IUB IAT: the integration branch, the commit it started at, the user's branch, when.
_int_load() {
  IB=""; IBASE=""; IUB=""; IAT=""
  [ -n "${INTFILE:-}" ] && [ -f "$INTFILE" ] && IFS=$'\t' read -r IB IBASE IUB IAT < "$INTFILE"
  IAT="${IAT%"$CR"}"; return 0
}
INT_ON="no"; WD="$PROJECT_DIR"   # WD: where merged work and the documents live (the integration folder while it is open)
if [ "$FINAL_ON" = "yes" ]; then _need int_open int_dir; int_open && { INT_ON="yes"; WD="$(int_dir)"; }; fi
_int_load
FINDINGS="${FINDINGS:-$HARNESS_DIR/progress/findings.tsv}"; ACCEPTED="${ACCEPTED:-$HARNESS_DIR/progress/accepted.tsv}"
FINALREP="${FINAL:-$HARNESS_DIR/progress/final_check.md}"

# features.json, read once: FIDS (list order); FS_<id> status, FA_<id> dependencies, FT_<id> title.
_feats_load() {
  local line id a t re='^[[:space:]]*[{]"id": "(F[0-9]+)", "status": "(pending|in_progress|done)", "title": "' \
    ra=', "after": \[([^]]*)\][}],?[[:space:]]*$' p2='\\' pq='\"' soh=$'\001' stx=$'\002'
  FIDS=""
  [ -f "$FEATURES" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%"$CR"}"
    [[ $line =~ $re ]] || continue
    id="${BASH_REMATCH[1]}"; eval "FS_$id=\${BASH_REMATCH[2]}"
    a=""; if [[ $line =~ $ra ]]; then a="${BASH_REMATCH[1]//\"/}"; a="${a// /}"; a="${a//,/ }"; fi
    t="${line#*\"title\": \"}"; t="${t//"$p2"/$soh}"; t="${t//"$pq"/$stx}"; t="${t%%\"*}"; t="${t//"$stx"/\"}"; t="${t//"$soh"/\\}"
    eval "FA_$id=\$a; FT_$id=\$t"
    FIDS="$FIDS $id"
  done < "$FEATURES"
  FIDS="${FIDS# }"
}
_feats_load
_st()    { REPLY=""; _safe_id "$1" && eval "REPLY=\${FS_$1-}"; return 0; }
_title() { REPLY=""; _safe_id "$1" && eval "REPLY=\${FT_$1-}"; return 0; }
_deps_open() { local d out=""; REPLY=""; _safe_id "$1" && eval "REPLY=\${FA_$1-}"; for d in $REPLY; do _st "$d"; [ "$REPLY" = done ] || out="$out $d"; done; REPLY="${out# }"; }
_running() { local i out=""; for i in $FIDS; do _st "$i"; [ "$REPLY" = in_progress ] && out="$out $i"; done; REPLY="${out# }"; }
_ready() { # pending, not waiting on the user, dependencies done (list order)
  local i out=""
  for i in $FIDS; do
    _st "$i"; [ "$REPLY" = pending ] || continue
    question_open "$i" && continue
    _deps_open "$i"; [ -z "$REPLY" ] || continue
    out="$out $i"
  done
  REPLY="${out# }"
}
has_scout() { _scout_file "$1"; }   # a scout report, or (1.8.1) a pre-scoped spec
# scores.tsv, read once: each feature's last docs record, roles record and verdict since its start.
_recs_load() {
  RECS="$NL"; [ -f "$SCORES" ] || return 0
  RECS="$NL$(awk -F '\t' '{ sub(/\r$/, "") }
    $2 == "start" { delete d[$3 " docs"]; delete d[$3 " roles"]; delete d[$3 " verdict"] }
    $2 == "docs" || $2 == "roles" { d[$3 " " $2] = $4 } $2 == "approve" || $2 == "reject" { d[$3 " verdict"] = $2 }
    END { for (k in d) print k " " d[k] }' "$SCORES")$NL"
}
_rec() { REPLY=""; case "$RECS" in *"$NL$1 $2 "*) REPLY="${RECS#*"$NL$1 $2 "}"; REPLY="${REPLY%%"$NL"*}";; esac; }   # <id> docs|roles|verdict
_left() { local i; for i in $1; do _rec "$i" docs; case "$REPLY" in batch\ *) echo "Left to the pass: $i: ${REPLY#batch }";; esac; done; }
# _pass — what a documentation pass covers. OB the open batch, TASKS its tasks, RUNL and DONEL those in progress and
# done; DUE the closed batches still due; BID the batch its report is named after; GRP one line
# "<batch> <base> <id,id,...>" per batch, oldest first.
_pass() {
  local line b base ids i; _batch_rec; OB="$BREC_ID"; TASKS=""; RUNL=""; DONEL=""; GRP=""
  _docs_due_ids; DUE="$REPLY"; BID="${OB:-${DUE##* }}"
  [ -f "$DOCSDUE" ] && while IFS= read -r line || [ -n "$line" ]; do
    IFS=$'\t' read -r b base ids <<< "${line%"$CR"}"
    [ -z "$b" ] || GRP="$GRP$b ${base:-none} $ids$NL"
  done < "$DOCSDUE"
  [ -n "$OB" ] || return 0
  _batch_tasks; TASKS="$REPLY"
  for i in $TASKS; do _st "$i"; case "$REPLY" in in_progress) RUNL="$RUNL $i";; done) DONEL="$DONEL $i";; esac; done
  DONEL="${DONEL# }"; RUNL="${RUNL# }"
  [ -z "$DONEL" ] || GRP="$GRP$OB ${BREC_BASE:-none} ${DONEL// /,}$NL"
}
_commit_ok() { git -C "$PROJECT_DIR" cat-file -e "$1^{commit}" 2>/dev/null; }
_is_doc() { # <file> — one of DOC_PATHS (patterns such as *.md: never expanded against the current folder)
  local e rc=1; set -f; for e in $DOC_PATHS; do covers "$e" "$1" && { rc=0; break; }; done; set +f; return $rc
}
in_list() { case " $2 " in *" $1 "*) return 0;; esac; return 1; }
_recs_load
STATE_ENTRIES="harness/features.json harness/progress/ harness/memory/ harness/docs/requirements.md"

# ---- the final check ----
_covered() { _need _int_tasks; _int_tasks; }   # -> REPLY: the tasks whose work is on the integration branch (teamlib)
_crits() { # <id ...> -> REPLY: their criterion ids (F001.1 ...); CRIT_LINES: "id<TAB>text" lines
  local i l out=""; CRIT_LINES=""; _need criteria_lines
  for i in "$@"; do
    while IFS= read -r l; do l="${l%"$CR"}"; [ -n "$l" ] || continue; CRIT_LINES="$CRIT_LINES$l$NL"; out="$out ${l%%$'\t'*}"; done < <(criteria_lines "$i")
  done
  REPLY="${out# }"
}
_crit_ok() { # <crit> — "F<digits>.<digits>" and a criterion of that feature
  case "$1" in F[0-9]*.[0-9]*) ;; *) return 1;; esac
  local f="${1%%.*}" n="${1#*.}"; case "$f$n" in *[!F0-9]*|F) return 1;; esac
  _safe_id "$f" || return 1; _st "$f"; [ -n "$REPLY" ] || return 1
  _crits "$f"; in_list "$1" "$REPLY"
}
_finding() { # <n> -> FN_CRIT FN_ISO FN_BASE FN_STATUS FN_TEXT (FN_CRIT "" = no such finding)
  FN_CRIT=""; FN_ISO=""; FN_BASE=""; FN_STATUS=""; FN_TEXT=""
  local n c i b s t
  [ -f "$FINDINGS" ] || return 0
  while IFS=$'\t' read -r n c i b s t || [ -n "$n" ]; do
    [ "$n" = "$1" ] || continue
    FN_CRIT="$c"; FN_ISO="$i"; FN_BASE="$b"; FN_STATUS="$s"; FN_TEXT="${t%"$CR"}"
  done < "$FINDINGS"
}
_open_list() { # -> REPLY: "n:crit" of each open finding
  REPLY=""; [ -f "$FINDINGS" ] || return 0
  REPLY="$(awk -F '\t' '{ sub(/\r$/, "") } $5 == "open" { printf "%s%s:%s", (o++ ? " " : ""), $1, $2 }' "$FINDINGS")"
}
_rounds() { # <crit> -> REPLY: findings recorded for it
  REPLY=0; [ -f "$FINDINGS" ] || return 0
  REPLY="$(awk -F '\t' -v c="$1" '$2 == c { k++ } END { print k + 0 }' "$FINDINGS")"
}
_files_high() { # <files, one per line> — one reaches a HIGH_RISK path (the matching _changed_high uses)
  local hs h f rc=1 files="$1"
  [ -n "$HIGH_RISK" ] && [ -n "$files" ] || return 1
  _words "$HIGH_RISK"; hs="$REPLY"
  while [ -n "$hs" ] && [ $rc -ne 0 ]; do
    h="${hs%%"$NL"*}"; hs="${hs#*"$NL"}"; [ -n "$h" ] || continue; _cb "$h"
    if [ -n "$REPLY" ]; then while IFS= read -r f; do [ -n "$f" ] && _base_overlaps "$REPLY" "$f" && { rc=0; break; }; done <<< "$files"
    else
      shopt -s nocasematch
      while IFS= read -r f; do [ -n "$f" ] && covers "$h" "$f" && { rc=0; break; }; done <<< "$files"
      shopt -u nocasematch
    fi
  done
  return $rc
}
_fix_sec_problems() { # -> one line per high-risk fix whose security review is missing, stale or not PASS
  local n c i b s t sha rep ct mt
  [ -f "$FINDINGS" ] || return 0
  while IFS=$'\t' read -r n c i b s t || [ -n "$n" ]; do
    s="${s%"$CR"}"; case "$s" in "fixed "*" high") ;; *) continue;; esac
    sha="${s#fixed }"; sha="${sha% high}"; rep="$HARNESS_DIR/progress/security-reviewer_fix$n.md"
    if [ ! -f "$rep" ]; then echo "finding $n ($c): its fix reaches a HIGH_RISK path: the security-reviewer reviews it (bash harness/bin/batch.sh refix $n) and writes harness/progress/security-reviewer_fix$n.md ending with \"Verdict: PASS\""; continue; fi
    ct="$(git -C "$PROJECT_DIR" log -1 --format=%ct "$sha" 2>/dev/null)"; mt="$(file_epoch "$rep")"
    case "$ct$mt" in ""|*[!0-9]*) ;; *) [ -n "$ct" ] && [ -n "$mt" ] && [ "$mt" -lt "$ct" ] && { echo "harness/progress/security-reviewer_fix$n.md is older than the fix of finding $n: the security-reviewer reviews it again"; continue; };; esac
    [ "$(report_verdict "$rep")" = "PASS" ] || echo "harness/progress/security-reviewer_fix$n.md has no \"Verdict: PASS\" (finding $n)"
  done < "$FINDINGS"
}
_best_model() { # <role> <id ...> -> REPLY: the model line of its highest rung among these tasks
  local r="$1" i top=0 at=""; shift
  for i in "$@"; do _rung "$i" "$r"; [ "$REPLY" -gt "$top" ] && { top="$REPLY"; at="$i"; }; done
  REPLY="$(model_line "$at" "$r")"
}
_int_note() { [ "$INT_ON" = "yes" ] && echo "Integration branch $IB (folder .worktrees/_pr): the batch's tasks merge there; $IUB gets them after the final check (bash harness/bin/batch.sh final, then: bash harness/bin/batch.sh close --pr)."; return 0; }

case "$cmd" in
  status)
    echo "Team mode: up to $PARALLEL tasks at once, $TESTS_AT_ONCE test run(s) at once, $AGENTS_AT_ONCE helpers at once; decisions: $DECIDE.${SERIAL_RESOURCES:+ Serial resources, one run at a time: $SERIAL_RESOURCES.}"
    _batch_rec; b="$BREC_ID"
    if [ -n "$b" ]; then
      echo "Open batch $b (checked; harness/progress/batch.md):"
      _batch_tasks
      for i in $REPLY; do
        _st "$i"; s="$REPLY"; is_parked "$i" && s="parked"
        _eff_risk "$i"; r="$REPLY"; _title "$i"
        echo "  $i  $s  risk $r  $REPLY"
      done
      batch_unchanged || echo "  batch.md changed after its check: bash harness/bin/batch.sh check"
    elif [ -f "$BATCH" ]; then
      _batch_id; echo "Draft plan ${REPLY:-without a '# Batch' line} (not checked yet): write the briefs, then bash harness/bin/batch.sh check"
    fi
    for i in $FIDS; do
      is_parked "$i" || continue
      _st "$i"; [ "$REPLY" = pending ] || continue
      if question_open "$i"; then echo "Parked: $i (waits on the user: $(question_text "$i"))"
      else echo "Parked: $i (answered; resume it: bash harness/bin/feature.sh start $i)"; fi
    done
    _running; run="$REPLY"; [ -n "$run" ] && echo "In progress: $run"
    _ready; rd="$REPLY"; line="Ready:"; uns=""
    for i in $rd; do
      if has_scout "$i"; then _eff_risk "$i"; line="$line $i (risk $REPLY)"; else line="$line $i (no scout report)"; uns="$uns $i"; fi
    done
    [ -n "$rd" ] || line="Ready: none"
    echo "$line"
    _docs_due_ids; [ -z "$REPLY" ] || echo "Documentation pass due for the pull request: $REPLY (bash harness/bin/batch.sh docs)"
    _int_note
    set -- $rd
    if [ -n "$b" ]; then
      _batch_tasks; bt="$REPLY"; open=""; ndone=0
      for i in $bt; do _st "$i"; case "$REPLY" in in_progress) open="$open $i";; pending) is_parked "$i" || open="$open $i";; done) ndone=$(( ndone + 1 ));; esac; done
      if [ -n "$open" ]; then
        who=""; [ -n "$run" ] && { sec_lean || review_lean || [ "$FINAL_ON" = "yes" ]; } && who="; who reviews what: bash harness/bin/batch.sh review"
        pass="; then the documentation pass"; perpr && pass=""
        echo "Next: start or finish the batch's tasks ($open )$who$pass; then: bash harness/bin/batch.sh close"
      elif [ "$ndone" -gt 0 ] && perpr; then
        fin=""; [ "$FINAL_ON" = "yes" ] && fin=", then the final check (bash harness/bin/batch.sh final)"
        echo "Next: bash harness/bin/batch.sh close (more batches follow). Or, before the pull request: bash harness/bin/batch.sh docs, then the documenter (harness/roles/documenter.md; $(model_line "" documenter))$fin, then: bash harness/bin/batch.sh close --pr"
      elif [ "$ndone" -gt 0 ]; then
        echo "Next: the documentation pass. Run the documenter (harness/roles/documenter.md; $(model_line "" documenter)); it writes harness/progress/documenter_$b.md. Then: bash harness/bin/batch.sh close"
        _left "$bt"
        # done moved the finished tasks' reports (their "Docs to update:" lists) to the archive.
        rp=""; ar="$(added_roles)"
        for i in $bt; do
          _st "$i"; [ "$REPLY" = done ] || continue
          for r in impl $ar; do f="$HARNESS_DIR/progress/archive/${r}_$i.md"; [ -f "$f" ] && rp="$rp ${f#"$PROJECT_DIR/"}"; done
        done
        if [ -n "$rp" ]; then echo "The finished tasks' reports (\"Docs to update:\" and the roles' rows):$rp"; fi
      else echo "Next: no task of batch $b was finished: bash harness/bin/batch.sh close"; fi
    elif [ -n "$run" ]; then echo "Next: finish $run (a batch starts when nothing else runs)."
    elif [ $# -eq 0 ]; then echo "Next: nothing is ready."
    elif [ $# -eq 1 ]; then echo "Next: one feature is ready: start it solo (no scouts, no plan): bash harness/bin/feature.sh start $rd"
    elif [ -n "$uns" ]; then echo "Next: scout them: bash harness/bin/batch.sh scouts"
    else echo "Next: bash harness/bin/batch.sh plan"; fi
    if [ -n "$uns" ] && [ -n "$b$run" ]; then echo "Meanwhile: read-only scouts for upcoming features may run now ($uns ): bash harness/bin/batch.sh scouts"; fi
    ;;

  scouts)
    ids=""
    if [ $# -gt 0 ]; then ids="$*"
    else
      k=0; _ready
      for i in $REPLY; do has_scout "$i" && continue; [ "$k" -ge "$AGENTS_AT_ONCE" ] && break; ids="$ids $i"; k=$(( k + 1 )); done
    fi
    set -- $ids
    if [ $# -eq 0 ]; then echo "Every ready feature has a scout report. Next: bash harness/bin/batch.sh plan"; exit 0; fi
    for i in "$@"; do _st "$i"; [ -n "$REPLY" ] || die "no feature $i"; done
    echo "Run one scout per feature (harness/roles/scout.md), up to $AGENTS_AT_ONCE at once. Each writes harness/progress/scout_<id>.md:"
    for i in "$@"; do _title "$i"; printf '  %s  %s  scout: ' "$i" "$REPLY"; model_line "$i" scout; done
    echo "Shared files (SHARED_FILES): ${SHARED_FILES:-none}; serial resources (SERIAL_RESOURCES): ${SERIAL_RESOURCES:-none}; high-risk paths (HIGH_RISK): ${HIGH_RISK:-none}."
    ;;

  plan)
    _batch_rec; [ -n "$BREC_ID" ] && die "batch $BREC_ID is open. Finish its tasks and close it first: bash harness/bin/batch.sh close"
    _running; [ -z "$REPLY" ] || die "$REPLY is in progress. A batch starts when nothing else runs: finish it first."
    old=""; if [ -f "$BATCH" ]; then _batch_id; old="$REPLY"; mv "$BATCH" "$BATCH.bak"; fi
    noscout="no"; unscouted=""; case "$*" in "") ;; --no-scout) noscout="yes";; *) die "usage: batch.sh plan [--no-scout]";; esac
    taken=""; highs=""; later=""
    for i in $FIDS; do
      _st "$i"; [ "$REPLY" = pending ] || continue
      if question_open "$i"; then later="$later- $i — waits on the user$NL"; continue; fi
      _deps_open "$i"; if [ -n "$REPLY" ]; then later="$later- $i — comes after $REPLY$NL"; continue; fi
      if ! has_scout "$i"; then
        [ "$noscout" = "yes" ] || { later="$later- $i — no scout report (bash harness/bin/batch.sh scouts, a pre-scoped spec, or plan --no-scout)$NL"; continue; }
        unscouted="$unscouted $i"
      fi
      _scout_questions "$i"; if [ -n "$REPLY" ]; then later="$later- $i — the scout has questions: $REPLY$NL"; continue; fi
      _eff_risk "$i"; eval "RK_$i=\$REPLY"
      if [ "$REPLY" = high ]; then highs="$highs $i"; continue; fi
      set -- $taken
      if [ $# -ge "$PARALLEL" ]; then later="$later- $i — the batch is full (PARALLEL=$PARALLEL)$NL"; continue; fi
      c=""; for t in $taken; do _clash "$i" "$t" scout && { c="$t: $REPLY"; break; }; done
      if [ -n "$c" ]; then later="$later- $i — overlaps $c$NL"; continue; fi
      taken="$taken $i"
    done
    if [ -z "$taken" ] && [ -n "$highs" ]; then
      set -- $highs; taken=" $1"; shift
      for i in "$@"; do later="$later- $i — high risk: one at a time, in a batch of its own$NL"; done
    else
      # One high-risk task may run beside low-risk ones only, when a seat is free and nothing clashes.
      alllow="yes"; for t in $taken; do eval "[ \"\$RK_$t\" = low ]" || alllow="no"; done
      set -- $taken; [ $# -gt 0 ] && [ $# -lt "$PARALLEL" ] || alllow="no"
      with=""
      for i in $highs; do
        if [ "$alllow" = "no" ]; then later="$later- $i — high risk: planned last, alone, in a later batch$NL"; continue; fi
        if [ -n "$with" ]; then later="$later- $i — high risk: one at a time, and $with is in this batch$NL"; continue; fi
        c=""; for t in $taken; do _clash "$i" "$t" scout && { c="$t: $REPLY"; break; }; done
        if [ -n "$c" ]; then later="$later- $i — high risk: overlaps $c$NL"; continue; fi
        with="$i"
      done
      [ -z "$with" ] || taken="$taken $with"
    fi
    set -- $taken
    if [ $# -le 1 ]; then
      [ -f "$BATCH.bak" ] && mv "$BATCH.bak" "$BATCH"
      if [ $# -eq 1 ]; then echo "Only $1 can go now: start it solo (no batch needed): bash harness/bin/feature.sh start $1"
      else echo "Nothing can go now."; fi
      [ -n "$later" ] && printf 'Later:\n%s' "$later"
      exit 0
    fi
    if [ -n "$old" ]; then bid="$old"
    else
      max=0
      for f in "$HARNESS_DIR"/progress/archive/batch_B*.md; do
        [ -f "$f" ] || continue; n="${f##*/batch_B}"; n="${n%.md}"; n="${n#"${n%%[!0]*}"}"
        case "$n" in ""|*[!0-9]*) continue;; esac; [ "$n" -gt "$max" ] && max="$n"
      done
      bid="$(printf 'B%03d' $(( max + 1 )))"
    fi
    {
      printf '# Batch %s\nCreated: %s\n' "$bid" "$(today)"
      printf 'Edit each task: Fence (a "- path" list; a folder ends in /), Shared, Brief. Then: bash harness/bin/batch.sh check\n'
      # The scouts' Docs: a document only one task changes, outside every SHARED_FILES path, joins that
      # task's fence; the others are left to the documentation pass (one writer).
      alld=""
      for i in $taken; do
        _scout "$i" Docs list; r="$REPLY"
        while [ -n "$r" ]; do _docname "${r%%"$NL"*}"; r="${r#*"$NL"}"; alld="$alld$i $REPLY$NL"; done
      done
      _words "$SHARED_FILES"; shw="$REPLY"
      for i in $taken; do
        _title "$i"; eval "rk=\$RK_$i"
        own=""; left=""; r="$alld"
        while [ -n "$r" ]; do
          x="${r%%"$NL"*}"; r="${r#*"$NL"}"
          [ "${x%% *}" = "$i" ] || continue
          d="${x#* }"; mine="yes"
          y="$alld"; while [ -n "$y" ]; do z="${y%%"$NL"*}"; y="${y#*"$NL"}"; [ "${z#* }" = "$d" ] && [ "${z%% *}" != "$i" ] && mine="no"; done
          y="$shw"; while [ -n "$y" ]; do z="${y%%"$NL"*}"; y="${y#*"$NL"}"; overlaps "$z" "$d" && mine="no"; done
          if [ "$mine" = "yes" ]; then own="$own$d$NL"; else case " $left " in *" $d "*) ;; *) left="${left:+$left }$d";; esac; fi
        done
        printf '\n## %s — %s\nRisk: %s\n' "$i" "$REPLY" "$rk"
        if in_list "$i" "$unscouted"; then printf 'Scout: skipped (plan --no-scout): the leader writes the whole fence\n'
        elif [ ! -f "$HARNESS_DIR/progress/scout_$i.md" ]; then printf 'Scout: none needed (pre-scoped spec harness/docs/specs/%s.md)\n' "$i"; fi
        printf 'Fence:\n'
        { _scout "$i" Touches list; printf '%s' "$REPLY"; branch_files "$i"; printf '%s' "$own"; } | LC_ALL=C sort -u | sed 's/^/- /'
        _scout "$i" Shared list; sh="${REPLY%"$NL"}"; sh="${sh//"$NL"/ }"   # inline words or a "- x" list
        printf 'Shared: %s\n' "$sh"
        [ -z "$left" ] || printf 'Left to the documentation pass (another task or a SHARED_FILES path has them; when done: feature.sh docs %s batch "..."): %s\n' "$i" "$left"
        _reuse_lines "$i"; printf '%s' "$REPLY"
        printf 'Brief:\n(TODO: the leader writes what to build, the interfaces it shares with the other tasks, and what it must not touch)\n'
      done
      printf '\n## Later\n%s' "$later"
    } > "$BATCH"
    rm -f "$BATCH.bak"
    log_event batch_plan "$bid$taken"
    echo "Wrote harness/progress/batch.md: batch $bid with$taken."
    [ -n "$later" ] && printf 'Later:\n%s' "$later"
    echo "Next: write each task's brief (and narrow fences if you like), then: bash harness/bin/batch.sh check"
    ;;

  check)
    [ -f "$BATCH" ] || die "no plan. Write one: bash harness/bin/batch.sh plan"
    probs=""; prob() { probs="$probs  - $1$NL"; }
    _batch_id; bid="$REPLY"; [ -n "$bid" ] || prob "harness/progress/batch.md has no '# Batch B<number>' line"
    _batch_rec; recheck="no"
    if [ -n "$BREC_ID" ]; then
      if [ "$BREC_ID" = "$bid" ]; then recheck="yes"; else prob "batch $BREC_ID is still open: close it first (bash harness/bin/batch.sh close)"; fi
    fi
    _batch_tasks; tasks="$REPLY"
    [ -n "$tasks" ] || prob "no tasks: each needs a section \"## F<id> — title\""
    first=""; [ "$recheck" = "yes" ] && first="${BREC_IDS//,/ }"
    active=""; anydone="no"
    for i in $tasks; do
      _st "$i"; st="$REPLY"
      [ -n "$st" ] || { prob "$i: no such feature"; continue; }
      case "$st" in
        done) if in_list "$i" "$first"; then anydone="yes"; else prob "$i is done already"; fi; continue;;
        in_progress) in_list "$i" "$first" || { prob "$i is in progress but not part of this batch"; continue; };;
        pending)
          # Parked inside this batch: no seat, no fence, no alone rule until feature.sh start resumes
          # it (start then checks its seat, its claims and the alone rule against the running tasks).
          is_parked "$i" && in_list "$i" "$first" && continue
          if question_open "$i"; then prob "$i waits on the user: $(question_text "$i")"; continue; fi
          _deps_open "$i"
          if [ -n "$REPLY" ]; then
            d="${REPLY%% *}"
            if in_list "$d" "$tasks"; then prob "$i comes after $d, which is in this batch: plan it in the next one"
            else prob "$i comes after $REPLY, which is not done"; fi
            continue
          fi;;
      esac
      _md_get "$BATCH" "$i" Scout field; skipped="$REPLY"
      has_scout "$i" || [ -n "$skipped" ] || prob "$i has no scout report (harness/progress/scout_$i.md) and no pre-scoped spec (harness/docs/specs/$i.md with Touches: and Questions:)"
      if [ -f "$HARNESS_DIR/progress/scout_$i.md" ]; then   # a risk that does not read as low, medium or high is not guessed (a spec without one: medium)
        _scout "$i" Risk field; rv="$REPLY"; _risk_rank "$rv"
        [ "$REPLY" -gt 0 ] || prob "$i: its scout report needs a Risk: line of low, medium or high${rv:+ (it says \"$rv\")}"
      fi
      _md_get "$BATCH" "$i" Risk field; rv="$REPLY"; _risk_rank "$rv"
      [ -z "$rv" ] || [ "$REPLY" -gt 0 ] || prob "$i: its Risk: line in the plan (\"$rv\") is not low, medium or high"
      _scout_questions "$i"; [ -z "$REPLY" ] || prob "$i: the scout has questions: $REPLY"
      _plan_brief "$i"
      case "$REPLY" in ""|*"(TODO: the leader writes"*) prob "$i: write its brief (what to build, shared interfaces, what not to touch) under Brief:";; esac
      _md_get "$BATCH" "$i" Fence list; fence="$REPLY"
      if [ -z "$fence" ]; then prob "$i has no fence (a \"- path\" list under Fence:)"
      else
        _scout "$i" Touches list; need="$REPLY"; bf="$(branch_files "$i")"; [ -n "$bf" ] && need="$need$bf$NL"
        seen=""
        while [ -n "$need" ]; do
          t="${need%%"$NL"*}"; need="${need#*"$NL"}"
          [ -n "$t" ] || continue
          case "$NL$seen" in *"$NL$t$NL"*) continue;; esac; seen="$seen$t$NL"
          base="$t"; is_pattern "$t" && { _cb "$t"; base="$REPLY"; }
          cov="no"; r="$fence"
          while [ -n "$r" ]; do
            e="${r%%"$NL"*}"; r="${r#*"$NL"}"
            if [ "$e" = "$t" ] || { [ -n "$base" ] && covers "$e" "$base"; }; then cov="yes"; break; fi
          done
          [ "$cov" = "yes" ] || prob "$i: the fence does not cover $t (from its scout report or its branch)"
        done
        r="$fence"
        while [ -n "$r" ]; do
          e="${r%%"$NL"*}"; r="${r#*"$NL"}"
          case "$e" in /*|[A-Za-z]:*) prob "$i: fence entry $e is not a path inside the project";; esac
          case "/$e/" in */../*) prob "$i: fence entry $e is not a path inside the project";; esac
          for s in $STATE_ENTRIES; do overlaps "$e" "$s" && { prob "$i: fence entry $e reaches harness state ($s); only the harness scripts write it"; break; }; done
        done
      fi
      active="$active $i"
    done
    set -- $active; na=$#
    [ "$na" -le "$PARALLEL" ] || prob "$na tasks would run at once; PARALLEL=$PARALLEL. Move some to Later"
    while [ $# -gt 1 ]; do
      a="$1"; shift
      for o in "$@"; do
        if _clash "$a" "$o" plan; then
          hint=""; case "$REPLY" in *" / "*) ;; *) hint="; if $REPLY is only used while a command runs, add it to SERIAL_RESOURCES in harness/config.sh";; esac
          prob "$a and $o overlap: $REPLY (one of them goes to Later$hint)"
        fi
        if _risk_conflict "$a" "$o"; then
          hi="$a"; x="$o"; _eff_risk "$a"; [ "$REPLY" = "high" ] || { hi="$o"; x="$a"; }
          _eff_risk "$x"; prob "$hi is high risk: it runs alone (only low-risk tasks may run beside it), and $x is $REPLY risk: move one of them to Later"
        fi
      done
    done
    _running; for i in $REPLY; do in_list "$i" "$tasks" || prob "$i is in progress outside the batch: finish it first"; done
    if [ "$recheck" = "yes" ] && [ "$anydone" = "yes" ]; then
      for i in $tasks; do in_list "$i" "$first" || prob "$i was added after a task of this batch was done: plan it in the next batch"; done
    fi
    mb="$(main_branch)"
    if [ "$INT_ON" = "yes" ] && [ "$mb" != "$IUB" ]; then
      prob "the integration branch $IB was made from $IUB, but the main folder is on ${mb:-a detached HEAD}: switch back to $IUB first"
    elif [ "$FINAL_ON" = "yes" ] && [ "$INT_ON" = "no" ] && [ -z "$mb" ]; then
      prob "the final check needs the main folder on a branch (not a detached HEAD)"
    fi
    if [ -n "$probs" ]; then printf 'batch.sh check refused %s:\n%s' "${bid:-the plan}" "$probs" >&2; exit 1; fi
    intnew="no"
    if [ "$FINAL_ON" = "yes" ] && [ "$INT_ON" = "no" ]; then
      # The final check: merged work waits on an integration branch made from the user's branch.
      _need int_create
      int_create "$bid" || die "could not open the integration branch; nothing was recorded."
      int_open || die "the integration branch was not opened; nothing was recorded."
      intnew="yes"
      INT_ON="yes"; WD="$(int_dir)"; _int_load
    fi
    if [ "$recheck" = "yes" ]; then
      base="$BREC_BASE"; ids="$BREC_IDS"
      for i in $tasks; do in_list "$i" "$first" || ids="$ids,$i"; done   # a task accepted in a freed seat joins the batch
    else base="$(git -C "$WD" rev-parse --verify -q HEAD 2>/dev/null)"; ids="${tasks// /,}"; fi
    put_text "$BATCHREC" "$bid $(batch_checksum) ${base:-none} $(epoch) $ids" || die "the batch was not recorded."
    score batch_check "$bid" "$tasks mode=$REVIEW_GRANULARITY at=$(now)"; log_event batch_check "$bid $tasks"
    echo "Batch $bid checked:$active. Start its tasks (at the same time is fine): bash harness/bin/feature.sh start <id>"
    _int_note
    for i in $active; do printf '  %s implementer: ' "$i"; model_line "$i" implementer; done
    set -- $active
    while [ $# -gt 1 ]; do
      a="$1"; shift
      for o in "$@"; do
        _serial_both "$a" "$o" plan || continue
        for s in $REPLY; do echo "  $a and $o both use $s: its runs queue, one at a time (bash harness/bin/feature.sh serial <id> $s -- <command>)"; done
      done
    done
    if [ "$intnew" = "yes" ] && [ -n "$WORKTREE_SETUP" ]; then
      # As feature.sh start does for a feature worktree, outside the lock: an install step can take longer than others wait.
      rm -rf "$LOCKDIR"; trap - EXIT
      echo "Running WORKTREE_SETUP in $WD ..."
      so="$(proj_sh "$WD" "$WORKTREE_SETUP" 2>&1)" \
        && echo "WORKTREE_SETUP done." \
        || echo "WARNING: WORKTREE_SETUP failed in $WD (the tests at close --pr may fail there):$(printf '\n%s' "$so" | tail -n 10)"
    fi
    ;;

  review)
    # Read-only: the passes the open batch's tasks need. feature.sh done enforces them.
    _pass
    [ -n "$OB" ] || { echo "No batch is open: a feature outside a batch is reviewed on its own."; exit 0; }
    [ -n "$RUNL" ] || { echo "No task of batch $OB is in progress: nothing to review."; exit 0; }
    if [ "$PRE_REVIEW" = "yes" ]; then   # 1.7.0: the mechanical checks first, without any AI
      nr=""; for i in $RUNL; do [ -f "$HARNESS_DIR/progress/impl_$i.md" ] && ! ready_ok "$i" && nr="$nr $i"; done
      [ -z "$nr" ] || echo "Not ready for a reviewer yet:$nr. First, for each: bash harness/bin/feature.sh ready <id> (lint, typecheck, approved checks; 0 AI tokens). Give every reviewer and added role harness/progress/diffsum_<id>.md first."
    fi
    if ! sec_lean && ! review_lean && [ "$FINAL_ON" = "no" ]; then
      echo "Each task is reviewed on its own (REVIEW_GRANULARITY=\"$REVIEW_GRANULARITY\", SECURITY_REVIEW_MODE=\"$SECURITY_REVIEW_MODE\" in harness/config.sh): $RUNL"
      exit 0
    fi
    _combinable; comb="$REPLY"
    if [ -n "$comb" ]; then
      echo "Combined review of $comb (low and medium risk), once all of them are built:"
      nob=""; for i in $comb; do [ -f "$HARNESS_DIR/progress/impl_$i.md" ] || nob="$nob $i"; done
      [ -z "$nob" ] || echo "  Not built yet (no harness/progress/impl_<id>.md):$nob"
      best() { # <role> <id ...> -> REPLY: the model line of its highest rung among these tasks
        local r="$1" i top=0 at=""; shift
        for i in "$@"; do _rung "$i" "$r"; [ "$REPLY" -gt "$top" ] && { top="$REPLY"; at="$i"; }; done
        REPLY="$(model_line "$at" "$r")"
      }
      if review_lean; then best reviewer $comb; echo "  reviewer: $REPLY; records: bash harness/bin/feature.sh review ${comb// /,} APPROVE \"...\" (a REJECT names one task)"
      elif [ "$FINAL_ON" = "yes" ]; then echo "  Code review: none when each is done (feature.sh done needs no APPROVE); the final check compares their criteria with the merged code at the end: bash harness/bin/batch.sh final"
      else echo "  Code review: each task on its own (REVIEW_GRANULARITY=\"$REVIEW_GRANULARITY\")"; fi
      if sec_lean; then
        for r in $COMBINED_ROLES; do
          [ -f "$HARNESS_DIR/roles/$r.md" ] || continue
          need=""; heavy=""; req="$(role_field "$r" required)"
          for i in $comb; do
            # As feature.sh done asks: a role named in the record always; else "always" or its paths:, unless
            # the task changed only documents and styles.
            light="yes"; light_change "$i" || { light="no"; heavy="yes"; }
            _rec "$i" roles; case "$REPLY" in none:*) ;; *) in_list "$r" "$REPLY" && { need="$need $i"; continue; };; esac
            [ "$light" = "no" ] || continue
            if [ "$req" = "always" ] || in_list "$r" "$(path_roles "$i" | tr '\n' ' ')"; then need="$need $i"; fi
          done
          if [ -n "$need" ]; then best "$r" $need; echo "  $r: $REPLY; report harness/progress/${r}_$OB.md with the line \"Covers:$need\""
          elif [ -z "$heavy" ]; then echo "  $r: skipped (documents and styles only)"
          elif [ "$r" = "test-reviewer" ]; then echo "  $r: skipped (no test changes${nob:+ so far})"
          else echo "  $r: skipped (no task needs it)"; fi
        done
      else echo "  Security and test review: each task on its own (SECURITY_REVIEW_MODE=\"$SECURITY_REVIEW_MODE\")"; fi
    fi
    own=""; for i in $RUNL; do in_list "$i" "$comb" || own="$own${own:+, }$i (high risk)"; done
    if [ -n "$own" ] && [ "$FINAL_ON" = "yes" ]; then
      own="$own: each its own code review (feature.sh review <id> APPROVE)"
      [ -f "$HARNESS_DIR/roles/security-reviewer.md" ] && own="$own and its own security review; the final check does not review their security again"
    fi
    [ -z "$own" ] || echo "On their own: $own"
    wait=""; for i in $TASKS; do _st "$i"; [ "$REPLY" = pending ] && ! is_parked "$i" && wait="$wait $i"; done
    [ -z "$wait" ] || echo "Not started yet:$wait (run this again once they are)"
    echo "Joint test run: finish the tasks one at a time (feature.sh done). Before the last one: bash harness/bin/feature.sh sync <id>. Its folder then holds the whole batch: run the integration or browser tests there once (with a serial resource: bash harness/bin/feature.sh serial <id> <resource> -- <command>), then done, which runs TEST_COMMAND on exactly the commit that is merged."
    [ "$FINAL_ON" = "no" ] || echo "Final check: done merges into the integration branch ($IB), not into ${IUB:-your branch}; batch.sh close --pr runs TEST_COMMAND once more on the whole branch before your branch gets it, unless done already tested exactly that commit."
    ;;

  docs)
    # Read-only: all the documenter needs, so it never scans the project.
    _pass
    [ -z "$RUNL" ] || echo "Still in progress in batch $OB: $RUNL. Finish or park them first, then run this again."
    [ -n "$GRP" ] || { echo "No documentation pass is due."; exit 0; }
    if [ -z "$RUNL" ]; then   # 1.8.0: the approved checks first (0 AI tokens), so no documenter is paid for code that goes back
      out="$(HX_TID="${IB:-$BID}" run_checks "$WD" 2>&1)" || { printf '%s\n' "$out" | tail -n 20; die "an approved check fails (harness/checks.tsv, global-checks.tsv): no documenter is needed yet. Fix it first, then: bash harness/bin/batch.sh docs"; }
    fi
    _docs_to_update() { # <impl report> -> REPLY: the text under each "Docs to update:"
      local line s r on="" got="" bul="" out=""
      while IFS= read -r line || [ -n "$line" ]; do
        line="${line%"$CR"}"; s="${line#"${line%%[!#*_ -]*}"}"; r="-"
        shopt -s nocasematch; case "$s" in "Docs to update"*) r="${s:14}"; r="${r#"${r%%[!*_ ]*}"}";; esac; shopt -u nocasematch
        case "$r" in ""|:*)
          on=1; got=""; bul=""; case "$line" in [-*]" "*) bul=1;; esac
          r="${r#"${r%%[!:*_ ]*}"}"; [ -z "$r" ] || { out="$out    $r$NL"; got=1; }
          continue;;
        esac
        [ -n "$on" ] || continue
        case "$line" in *[![:space:]]*) ;; *) [ -z "$got" ] || on=""; continue;; esac
        case "$line" in
          "#"*) on=""; continue;;
          [-*]" "*) [ -z "$bul" ] || { on=""; continue; };;   # the key was a bullet itself: this is the next key
          [[:space:]]*) ;;
          *) _is_key "$line" && { on=""; continue; };;
        esac
        out="$out    $line$NL"; got=1
      done < "$1"
      REPLY="$out"
    }
    names=""; ids=""; from=""; gone=""; r="$GRP"
    while [ -n "$r" ]; do
      read -r b base x <<< "${r%%"$NL"*}"; r="${r#*"$NL"}"
      names="$names $b"; ids="$ids ${x//,/ }"
      if ! _commit_ok "$base"; then gone="$gone $b"; elif [ -z "$from" ]; then from="$base"; fi
    done
    echo "Documentation pass for$names: the report is harness/progress/documenter_$BID.md, ending with \"Verdict: PASS\" or \"Verdict: FINDINGS (n)\"."
    echo "Documenter (harness/roles/documenter.md): $(model_line "" documenter)"
    _left "$ids"
    echo "Docs to update, from the tasks' reports:"
    for i in $ids; do
      f="$HARNESS_DIR/progress/archive/impl_$i.md"; [ -f "$f" ] || f="$HARNESS_DIR/progress/impl_$i.md"
      _title "$i"
      if [ ! -f "$f" ]; then echo "  $i  $REPLY: no report (impl_$i.md)"; continue; fi
      echo "  $i  $REPLY (${f#"$PROJECT_DIR/"}):"
      _docs_to_update "$f"; printf '%s' "${REPLY:-    (nothing under \"Docs to update:\")$NL}"
    done
    [ -z "$gone" ] || echo "The commit these batches were checked at is gone (a rebase?):$gone. The list below may lack their changes, and each document left to them needs an \"Unchanged: <document> — why\" line in the report (\"updated in this pass\" is a reason)."
    if [ -n "$from" ]; then
      echo "Changed files (git diff --stat $from HEAD):"
      git -C "$WD" -c core.quotePath=false diff --stat=200 "$from" HEAD -- . $(state_pathspec)
      echo "Only when a line above is not enough to write a document: git diff $from HEAD -- <that file>"
    else echo "No commit is left to compare with: there is no list of changed files."; fi
    pr=""; perpr && pr=" --pr"
    if [ "$INT_ON" = "yes" ]; then
      echo "Work in .worktrees/_pr (the integration branch $IB): read and write the documents there, and run these git commands there."
      echo "Then the final check (bash harness/bin/batch.sh final), then: bash harness/bin/batch.sh close$pr"
    else echo "Then: bash harness/bin/batch.sh close$pr"; fi
    ;;

  close)
    # Commit the changed documents, archive the plan, end the batch. The documentation pass is checked
    # here, or (DOC_PASS_MODE="per_pr", no --pr) written down in docs_due.tsv for the pull request.
    pr="no"; case "$*" in "") ;; --pr) pr="yes";; *) die "usage: batch.sh close [--pr]";; esac
    prob() { probs="$probs  - $1$NL"; }
    refuse_close() { printf 'batch.sh close refused %s:\n%s' "$BID" "$1" >&2; exit 1; }
    # _close_checks — everything that can refuse before the tests; nothing is written.
    _close_checks() {
    _pass; probs=""
    if [ -z "$OB" ]; then
      if [ "$pr" = "yes" ]; then [ -n "$GRP" ] || [ "$INT_ON" = "yes" ] || die "nothing to close: no batch is open and no documentation pass is due."
      else die "no batch is open (batch.sh check opens one).${DUE:+ The documentation pass for $DUE is due: bash harness/bin/batch.sh docs, then: bash harness/bin/batch.sh close --pr}"; fi
    fi
    for i in $RUNL; do
      if [ "$pr" = "yes" ] && [ "$INT_ON" = "yes" ]; then prob "$i is in progress: finish it (done) first"
      else prob "$i is in progress: finish it (done) or park it first"; fi
    done
    if review_lean && [ "$REQUIRE_REVIEW" = "yes" ]; then
      for i in $DONEL; do _rec "$i" verdict; [ "$REPLY" = approve ] || prob "$i is done without an APPROVE"; done
    fi
    rep="$HARNESS_DIR/progress/documenter_$BID.md"
    final="yes"; perpr && [ "$pr" = "no" ] && [ ! -f "$rep" ] && final="no"
    [ "$FINAL_ON" = "yes" ] && [ "$pr" = "no" ] && final="no"   # the final check: the documentation pass is checked once, at close --pr
    if [ "$final" = "yes" ]; then
      if [ -f "$BATCHDONE" ] || [ -n "$DUE" ]; then
        if [ ! -f "$rep" ]; then prob "no documenter report: harness/progress/documenter_$BID.md (harness/roles/documenter.md), ending with \"Verdict: PASS\""
        elif [ "$BATCHDONE" -nt "$rep" ]; then prob "harness/progress/documenter_$BID.md is older than the last task finished: run the documenter again"
        elif [ "$(report_verdict "$rep")" != "PASS" ]; then prob "harness/progress/documenter_$BID.md has no \"Verdict: PASS\" (fix its findings, then run it again)"
        fi
      fi
      # Documents the tasks left to this pass (feature.sh docs <id> batch ...) must have changed since
      # their batch was checked, or the report says why not: "Unchanged: <document> — why".
      unch=""
      if [ -f "$rep" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
          line="${line%"$CR"}"; s="${line#"${line%%[!*_ -]*}"}"
          case "$s" in Unchanged:*) ;; *) continue;; esac
          s="${s#Unchanged:}"; s="${s#"${s%%[!*_ ]*}"}"; d="${s%% *}"; why="${s#* }"
          [ -n "$d" ] && [ "$why" != "$s" ] && [ -n "${why//[[:space:]—:*_-]/}" ] || continue
          _docname "$d"; unch="$unch$REPLY$NL"   # the same reading as feature.sh docs <id> batch
        done < "$rep"
      fi
      r="$GRP"
      while [ -n "$r" ]; do
        read -r b base ids <<< "${r%%"$NL"*}"; r="${r#*"$NL"}"
        when="since the batch was checked"; [ "$b" = "$OB" ] || when="since batch $b was checked"
        gone="no"; { perpr || [ "$b" != "$OB" ]; } && ! _commit_ok "$base" && gone="yes"
        for i in ${ids//,/ }; do
          _rec "$i" docs; case "$REPLY" in batch\ *) ;; *) continue;; esac
          for d in ${REPLY#batch }; do
            case "$NL$unch" in *"$NL$d$NL"*) continue;; esac
            if [ "$gone" = "yes" ]; then
              prob "$d was left to this pass by $i, and the commit batch $b was checked at ($base) is gone (a rebase?), so its change cannot be checked. Add to the report: Unchanged: $d — why (\"updated in this pass\" is a reason)"; continue
            fi
            ch="$(git -C "$WD" -c core.quotePath=false diff --name-only "$base" -- "$d" 2>/dev/null)"
            [ -n "$ch" ] || git -C "$WD" cat-file -e "$base:$d" 2>/dev/null || { [ -f "$WD/$d" ] && ch="new"; }
            [ -n "$ch" ] || prob "$d was left to this pass by $i but has not changed $when. Update it, or add to the report: Unchanged: $d — why"
          done
        done
      done
    fi
    # Only documentation is committed here; any other change is the user's to decide.
    docs=""; other=""; inst=""; skip=""
    while IFS= read -r -d '' ent; do
      if [ -n "$skip" ]; then skip=""; continue; fi
      xy="${ent%"${ent#??}"}"; f="${ent#???}"
      case "$xy" in R*|C*) skip="yes";; esac
      instate="no"; for s in $STATE_PATHS; do case "$f" in "$s"|"$s"/*) instate="yes";; esac; done
      [ "$instate" = "yes" ] && continue
      # Instruction and agent files change what every AI session does: never part of this commit.
      shopt -s nocasematch
      case "/$f" in */AGENTS.md|*/CLAUDE.md|*/CLAUDE.local.md|/.claude/*|/harness/roles/*|/harness/skills/*|/harness/bin/*|/harness/hooks/*|/harness/checks.tsv|/harness/global-checks.tsv)
        shopt -u nocasematch; inst="$inst    $f$NL"; continue;; esac
      shopt -u nocasematch
      if _is_doc "$f"; then docs="$docs$f$NL"; else other="$other    $f$NL"; fi
    done < <(git -C "$WD" -c core.quotePath=false status --porcelain -z --untracked-files=all --no-renames 2>/dev/null)
    [ -z "$inst" ] || prob "instruction or agent files changed (AGENTS.md, CLAUDE.md, .claude/, harness/roles/, skills/, bin/, hooks/) or approved checks (checks.tsv, global-checks.tsv). The documentation pass never commits them; the user decides what to do with them:$NL${inst%"$NL"}"
    [ -z "$other" ] || prob "changes that are not documentation (DOC_PATHS=\"$DOC_PATHS\"); the user decides what to do with them:$NL${other%"$NL"}"
    [ -n "$probs" ] || return 0
    docs_per_pr && [ "$pr" = "no" ] && [ "$final" = "yes" ] \
      && probs="$probs  (harness/progress/documenter_$BID.md exists, so this close checks the whole documentation pass. To leave the pass for the pull request, move that file away.)$NL"
    refuse_close "$probs"
    }
    # _untested — the main folder holds project changes that the last done did not test.
    _untested() {
      local sha="" f
      [ "$INT_ON" = "yes" ] && return 1   # the final check runs the tests once, at close --pr
      review_lean && [ -n "$TEST_COMMAND" ] && [ "$KNOWN_RED" != "yes" ] && [ -f "$BATCHDONE" ] || return 1
      IFS= read -r sha < "$BATCHDONE"; sha="${sha%"$CR"}"; [ -n "$sha" ] || return 1
      _commit_ok "$sha" || return 0   # rewritten history: nothing says these files were tested
      while IFS= read -r -d '' f; do _is_doc "$f" || return 0; done \
        < <(git -C "$PROJECT_DIR" diff -z --name-only --no-renames "$sha" HEAD -- . $(state_pathspec) 2>/dev/null)
      return 1
    }
    # _final_checks — close --pr with the final check: everything that must hold before the user's branch gets
    # the integration branch. FC_IDS the tasks it covers, FC_CRITS their criteria. Nothing is written.
    _final_checks() {
      local c s f line mb
      _need final_problems run_checks criteria_lines int_own_only int_tested_at
      probs=""; _int_load; _covered; FC_IDS="$REPLY"; _crits $FC_IDS; FC_CRITS="$REPLY"
      FC_OWN="no"; int_own_only $FC_IDS && FC_OWN="yes"   # 1.6.0: every task reviewed on its own, nothing changed since
      while IFS= read -r line; do [ -n "$line" ] && prob "$line"; done < <(_fix_sec_problems)
      { [ -n "$IB" ] && git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$IB"; } || prob "the integration branch ${IB:-(none)} is missing (harness/progress/integration.tsv)"
      mb="$(main_branch)"; [ -n "$IUB" ] && [ "$mb" = "$IUB" ] || prob "the main folder is on ${mb:-a detached HEAD}, but the integration branch was made from ${IUB:-(unknown)}: switch back to it"
      git -C "$WD" rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1 && prob ".worktrees/_pr is in the middle of a merge: resolve and commit it there first"
      _int_users   # 1.8.0: never delete the branch under work that must still merge into it
      for c in $REPLY; do prob "$c started from $IB and is not finished$(is_parked "$c" && echo " (parked)"): closing deletes that branch, and $c could never be merged. Finish it first, or set its work aside on a branch of its own: bash harness/bin/feature.sh rollback $c \"why\""; done
      for c in $FC_IDS; do question_open "$c" && prob "$c waits on the user: $(question_text "$c")"; done
      s="$(lesson_due)"; [ -z "$s" ] || prob "a lesson is due ($s): bash harness/bin/learn.sh --cause <tag> \"...\""
      _open_list
      for c in $REPLY; do prob "finding ${c%%:*} (${c#*:}) is open: the builder fixes it in .worktrees/_pr, then: bash harness/bin/batch.sh fixed ${c%%:*}"; done
      if [ -n "$FC_CRITS" ] && [ "$FC_OWN" = "no" ]; then
        while IFS= read -r line; do [ -n "$line" ] && prob "$line"; done < <(final_problems $FC_CRITS)
      fi
      if [ -n "$IB" ] && [ -n "$IUB" ] && ! git -C "$PROJECT_DIR" merge-base --is-ancestor "$IUB" "$IB" 2>/dev/null; then
        prob "$IUB has commits the integration branch lacks: bring $IUB into the integration branch: bash harness/bin/batch.sh sync"
      fi
      # The approved checks change only by the user (learn.sh check approve), never through merged work.
      for f in harness/checks.tsv harness/global-checks.tsv; do
        [ -n "$IB" ] && [ -n "$IUB" ] && ! git -C "$PROJECT_DIR" diff --quiet "$IUB" "$IB" -- "$f" 2>/dev/null || continue
        prob "$f differs between $IUB and the integration branch: the approved checks change only by the user (bash harness/bin/learn.sh check approve), the global ones only by an upgrade on $IUB (then: bash harness/bin/batch.sh sync). The user decides"
      done
      [ -z "$(git -C "$PROJECT_DIR" status --porcelain --untracked-files=no -- . $(state_pathspec) 2>/dev/null)" ] \
        || prob "the main folder has uncommitted changes to tracked files: ${IUB:-your branch} moves forward only without them. The user decides: commit or stash them"
      [ -z "$probs" ] || refuse_close "$probs"
    }
    NEWCHECK="Did this work show a mistake that a fast one-line command could have caught? Propose it (bash harness/bin/learn.sh check propose [--scope global|project|workflow] <cause> \"<command>\" \"why\") and ask the user: Global, Project or Dismiss."
    FPR="no"; [ "$INT_ON" = "yes" ] && [ "$pr" = "yes" ] && FPR="yes"
    _close_checks
    if [ "$FPR" = "yes" ]; then
      # The order is fixed here: the checks above, the final report, then the tests once on the integration
      # branch (its documents not yet committed: they are documents only), the approved checks, and only then
      # does the user's branch move. As in feature.sh done, the lock is not held while the tests run.
      _final_checks
      ihead="$(git -C "$WD" rev-parse --verify -q HEAD)"; uhead="$(git_head)"; rm -rf "$LOCKDIR"; trap - EXIT
      if int_tested_at "$ihead"; then
        echo "No second test run: feature.sh done ran TEST_COMMAND on exactly this commit of $IB ($(printf '%s' "$ihead" | cut -c1-8)), and nothing changed since."
      elif [ -n "$TEST_COMMAND" ] && [ "$KNOWN_RED" != "yes" ]; then
        echo "The final check holds: running the tests once on the integration branch $IB ..."
        slot_note
        out="$(HX_TK=close HX_TID="$IB" run_tests "$WD" 2>&1)"; rc=$?
        if no_slot "$out" "$rc"; then printf '%s\n' "$out" | tail -n 3; echo "Nothing was recorded or closed. Run close --pr again."; exit 75; fi
        if [ $rc -ne 0 ]; then
          printf '%s\n' "$out" | tail -n 40
          refuse_close "  - the tests fail on the integration branch ($TEST_COMMAND, exit $rc). Record what broke: bash harness/bin/batch.sh fix <crit> \"...\"; the builder fixes it in .worktrees/_pr; bash harness/bin/batch.sh fixed <n>; then close --pr again$NL"
        fi
      else echo "No test run on the integration branch: TEST_COMMAND is empty or KNOWN_RED=yes in harness/config.sh."
      fi
      out="$(HX_TID="$IB" run_checks "$WD" 2>&1)"; rc=$?
      if [ $rc -ne 0 ]; then printf '%s\n' "$out" | tail -n 20; refuse_close "  - an approved check fails on the integration branch (harness/checks.tsv, global-checks.tsv): fix it, then close --pr again$NL"; fi
      state_lock; _feats_load; _recs_load; _close_checks; _final_checks
      [ "$(git -C "$WD" rev-parse --verify -q HEAD)" = "$ihead" ] && [ "$(git_head)" = "$uhead" ] \
        || refuse_close "  - new commits arrived on $IB or $IUB while the tests ran: close --pr again$NL"
    fi
    if _untested; then
      # As in feature.sh done, the lock is not held while the tests run; everything is checked again after.
      head="$(git_head)"; rm -rf "$LOCKDIR"; trap - EXIT
      echo "Project files changed after the last done tested them: running the tests on the merged batch ..."
      slot_note
      out="$(HX_TK=close HX_TID="${BID:--}" run_tests 2>&1)"; rc=$?
      if no_slot "$out" "$rc"; then printf '%s\n' "$out" | tail -n 3; echo "Nothing was recorded or closed. Run close again."; exit 75; fi
      if [ $rc -ne 0 ]; then
        printf '%s\n' "$out" | tail -n 40
        refuse_close "  - the tests fail on the merged batch ($TEST_COMMAND, exit $rc): a commit made outside feature.sh done broke them. Fix it in the main folder and commit, then close again$NL"
      fi
      state_lock; _feats_load; _recs_load; _close_checks
      [ "$(git_head)" = "$head" ] || refuse_close "  - the main folder got new commits while the tests ran: close again$NL"
    fi
    if [ "$pr" = "yes" ] && [ "$FPR" = "no" ]; then   # with the final check they ran above
      out="$(HX_TID="${BID:--}" run_checks "$WD" 2>&1)" \
        || { printf '%s\n' "$out" | tail -n 20; refuse_close "  - an approved check fails (harness/checks.tsv, global-checks.tsv): fix it and commit, then close --pr again$NL"; }
    fi
    set -- $DUE; [ -z "$DONEL" ] || in_list "$OB" "$DUE" || set -- "$@" "$OB"; covered="$*"   # the batches of this pass
    word="batch"; [ $# -gt 1 ] && word="batches"
    if [ "$final" = "yes" ]; then what="the documentation pass"; cm="harness: documentation pass for $word ${covered:-$BID}"
    else what="the changed documents"; cm="harness: documents changed during batch $OB"; fi
    committed="no documentation changes to commit"
    if [ -n "$docs" ]; then
      set --; r="$docs"; while [ -n "$r" ]; do set -- "$@" "${r%%"$NL"*}"; r="${r#*"$NL"}"; done
      git -C "$WD" add -A -- "$@" && hx_git -C "$WD" commit -q -m "$cm" -- "$@" \
        || die "git commit of the documentation failed; nothing was archived. Is your git user.name / user.email set?"
      committed="committed $what as $(git -C "$WD" rev-parse --short HEAD): $*"
    fi
    ar="$HARNESS_DIR/progress/archive"; mkdir -p "$ar"
    if [ "$FPR" = "yes" ]; then
      # Every check passed: only now does the user's branch get the integration branch (fast-forward only).
      isha="$(git -C "$WD" rev-parse --verify -q HEAD)"
      ffout="$(git -C "$PROJECT_DIR" merge --ff-only -q "$isha" 2>&1)" \
        || refuse_close "  - $IUB could not be moved forward to the integration branch ($isha): ${ffout:-not a fast-forward}. If $IUB has new commits: bash harness/bin/batch.sh sync; then close --pr again$NL"
      nc=0; ns=0; na=0
      for c in $FC_CRITS; do
        nc=$(( nc + 1 )); _final_row "$c"
        if [ "$REPLY" = "SHIPPED" ]; then ns=$(( ns + 1 )); elif accepted "$c"; then na=$(( na + 1 )); fi
      done
      nf=0; [ -f "$FINDINGS" ] && nf="$(grep -c . "$FINDINGS")"
      tail="${IB##*/}"
      [ -f "$FINALREP" ] && mv "$FINALREP" "$ar/final_check_$tail.md"
      [ -f "$FINDINGS" ] && mv "$FINDINGS" "$ar/findings_$tail.tsv"
      [ -f "$ACCEPTED" ] && mv "$ACCEPTED" "$ar/accepted_$tail.tsv"
      for f in "$HARNESS_DIR"/progress/security-reviewer_fix*.md; do [ -f "$f" ] && mv "$f" "$ar/$(basename "$f" .md)_$tail.md"; done
      rmnote=""; rmwhy="$(int_remove 2>&1)" || rmnote=" The integration folder .worktrees/_pr could not be removed (${rmwhy:-no reason given}). Nothing is lost: everything in $IB is on $IUB. Delete nothing by hand; close what uses that folder, then: bash harness/bin/batch.sh cleanup"
      if [ "$FC_OWN" = "yes" ]; then
        score final_own "$IB" "tasks=$(set -- $FC_IDS; echo $#) criteria=$nc"; log_event final_own "$IB $FC_IDS"
        echo "No combined final check was needed: every task ($FC_IDS) is high risk and was reviewed on its own. $IUB moved forward to $(git -C "$PROJECT_DIR" rev-parse --short HEAD).$rmnote"
      else
        score final_check "$IB" "criteria=$nc shipped=$ns accepted=$na findings=$nf"; log_event final_check "$IB $nc criteria"
        echo "Final check passed ($nc criteria: $ns shipped, $na accepted by the user; $nf findings): $IUB moved forward to $(git -C "$PROJECT_DIR" rev-parse --short HEAD). The report is in harness/progress/archive/final_check_$tail.md.$rmnote"
      fi
    fi
    if [ "$final" = "yes" ]; then
      for b in $covered $BID; do f="$HARNESS_DIR/progress/documenter_$b.md"; [ -f "$f" ] && mv "$f" "$ar/"; done
      rm -f "$DOCSDUE" "$BATCHDONE"
    elif [ -n "$DONEL" ] && ! in_list "$OB" "$DUE"; then
      printf '%s\t%s\t%s\n' "$OB" "${BREC_BASE:-none}" "${DONEL// /,}" >> "$DOCSDUE"
    fi
    if [ -z "$OB" ]; then
      score docs_pass "$BID" "batches: $covered"; log_event docs_pass "$covered"
      echo "Documentation pass finished for $covered: $committed."
      pending_checks; [ "$pr" = "no" ] || echo "$NEWCHECK"
      echo "Next: the pull request."
      exit 0
    fi
    mv "$BATCH" "$ar/batch_$OB.md"
    for r in $(added_roles); do f="$HARNESS_DIR/progress/${r}_$OB.md"; [ -f "$f" ] && mv "$f" "$ar/"; done
    for i in $DONEL; do [ -f "$HARNESS_DIR/progress/scout_$i.md" ] && mv "$HARNESS_DIR/progress/scout_$i.md" "$ar/scout_${i}_$OB.md"; done
    rm -f "$BATCHREC"
    score batch_close "$OB" "done:${DONEL:+ }${DONEL:- none} at=$(now)"; log_event batch_close "$OB"
    echo "Closed batch $OB: $committed. The plan is in harness/progress/archive/batch_$OB.md."
    [ "$final" = "no" ] || [ -z "$DUE" ] || echo "The documentation pass is finished for $covered."
    if [ "$final" = "no" ] && [ -s "$DOCSDUE" ]; then
      fin=""; [ "$INT_ON" = "yes" ] && fin=", the final check (bash harness/bin/batch.sh final)"
      echo "The documentation pass is due once, before the pull request: bash harness/bin/batch.sh docs$fin, then: bash harness/bin/batch.sh close --pr"
    fi
    pending_checks; [ "$pr" = "no" ] || echo "$NEWCHECK"
    if [ "$pr" = "yes" ] && perpr; then echo "Next: the pull request. More batches after it: bash harness/bin/batch.sh"
    else echo "Next: bash harness/bin/batch.sh (plan the next batch)."; fi
    ;;

  cleanup)
    # What close --pr does last, when it could not: only when nothing can be lost.
    _pass
    [ -n "$IB" ] || die "no integration branch is recorded (harness/progress/integration.tsv): nothing to clean up."
    [ -z "$OB" ] || die "batch $OB is open: finish it first (bash harness/bin/batch.sh)."
    if git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$IB"; then
      git -C "$PROJECT_DIR" merge-base --is-ancestor "$IB" "${IUB:-HEAD}" 2>/dev/null || die "$IB has work that ${IUB:-your branch} does not have: it is not cleaned up. Close it: bash harness/bin/batch.sh close --pr"
    fi
    _int_users; [ -z "$REPLY" ] || die "$REPLY started from $IB and must still merge there: $INT_USERS_HOW bash harness/bin/feature.sh rollback <id> \"why\""
    int_remove || die "nothing was cleaned up."
    echo "Removed the integration folder .worktrees/_pr, its branch $IB and its records. Everything in it is on ${IUB:-your branch}."
    ;;

  final)
    # Read-only: what the final check covers, for one reviewer, and the report it writes.
    final_only; _need criteria_lines accepted
    [ "$INT_ON" = "yes" ] || die "no integration branch is open: batch.sh check opens one with the first batch."
    _pass; _covered; ids="$REPLY"
    [ -z "$RUNL" ] || echo "Still in progress in batch $OB: $RUNL. The final check covers done tasks only: finish them first, then run this again."
    [ -n "$ids" ] || { echo "No task is done on the integration branch $IB yet: nothing to check."; exit 0; }
    if [ -z "$RUNL" ] && int_own_only $ids; then
      echo "No combined final check is needed: every task on the integration branch $IB ($ids) is high risk and was reviewed on its own (its own APPROVE, the security-reviewer and every required role PASS), no finding was recorded, and nothing was committed there since. No harness/progress/final_check.md is required."
      echo "Next: bash harness/bin/batch.sh close --pr (it runs the approved checks; the tests only if the branch changed after done)."
      exit 0
    fi
    # 1.7.0: the mechanical checks run here first, so the reviewer is woken only for what needs judgement.
    if [ "$PRE_REVIEW" = "yes" ]; then
      t0=$SECONDS
      if [ -n "$PRE_REVIEW_COMMAND" ]; then
        out="$( ( unset HX_IN_MAIN HX_FROM_WORKTREE; proj_sh "$WD" "$PRE_REVIEW_COMMAND" ) < /dev/null 2>&1)"; rc=$?
        timing precheck "$IB" $(( SECONDS - t0 )) 0 "$rc"
        if [ $rc -ne 0 ]; then
          printf '%s\n' "$out" | tail -n 40
          die "the pre-review checks fail on the integration branch (PRE_REVIEW_COMMAND, exit $rc): no reviewer is needed yet. Record what broke (bash harness/bin/batch.sh fix <crit> \"...\"), the builder fixes it in .worktrees/_pr, then: bash harness/bin/batch.sh final"
        fi
      fi
      out="$(HX_TID="$IB" run_checks "$WD" 2>&1)" || { printf '%s\n' "$out" | tail -n 20; die "an approved check fails on the integration branch (harness/checks.tsv, global-checks.tsv): no reviewer is needed yet. Fix it in .worktrees/_pr, then: bash harness/bin/batch.sh final"; }
      echo "Pre-review checks passed on $IB (${PRE_REVIEW_COMMAND:-no PRE_REVIEW_COMMAND}; the approved checks): the reviewer does not run them again."
    fi
    hygiene_run "$WD" "$IB" || die "$REPLY."
    if [ -n "$HYG_LINE" ]; then   # 1.9.0: across the tasks of the pull request
      echo "Hygiene check on $IB: $HYG_LINE. For the leader, not a criterion: copies or dead code these tasks left become a cleanup task (harness/roles/leader.md, \"Cleanup\"); the reviewer leaves them out of the report."
      [ -z "$HYG_OUT" ] || printf '%s\n' "$HYG_OUT" | sed 's/^/    /'
    fi
    _crits $ids; crits="$REPLY"; lines="$CRIT_LINES"
    _best_model reviewer $ids
    echo "Final check of the integration branch $IB: one reviewer (harness/roles/reviewer.md; $REPLY) compares every criterion below with the merged code and its tests. It reads in .worktrees/_pr and changes nothing there."
    echo "Report: harness/progress/final_check.md, one row per criterion, in this format:"
    echo "    Covers: $ids"
    echo "    | F001.1 | SHIPPED | src/a.ts:12; tests/a.test.ts \"rejects empty name\" |"
    echo "    | F001.2 | MISSING | no handler for ... |"
    echo "    | F002.1 | DIFFERENT | src/b.ts:40 rounds down, spec says up |"
    echo "    Verdict: PASS            (or: Verdict: FINDINGS (n))"
    echo "Status: SHIPPED, MISSING or DIFFERENT. Evidence: a path:line, or the word test and the test's name."
    echo "Criteria (F001.2 = the 2nd criterion of F001):"
    r="$lines"
    while [ -n "$r" ]; do
      l="${r%%"$NL"*}"; r="${r#*"$NL"}"; c="${l%%$'\t'*}"; a=""
      accepted "$c" && a="  (the user accepted a difference)"
      echo "  $c  ${l#*$'\t'}$a"
    done
    for i in $ids; do case " $crits " in *" $i."*) ;; *) echo "  $i  (no criteria in harness/features.json: nothing to compare)";; esac; done
    own=""; for i in $ids; do [ -f "$HARNESS_DIR/progress/archive/security-reviewer_$i.md" ] && own="$own $i"; done
    [ -z "$own" ] || echo "Security reviewed on their own already:$own. Do not review their security again."
    _open_list; [ -z "$REPLY" ] || echo "Open findings (number:criterion): $REPLY"
    if [ -n "$IBASE" ] && _commit_ok "$IBASE"; then
      echo "Changes on the integration branch (git -C .worktrees/_pr diff $IBASE HEAD):"
      git -C "$WD" -c core.quotePath=false diff --stat=200 "$IBASE" HEAD -- . $(state_pathspec)
    else echo "The commit the integration branch started at (${IBASE:-unknown}) is gone: compare with ${IUB:-your branch} instead (git -C .worktrees/_pr diff $IUB HEAD)."; fi
    echo "Then, for each row that is not SHIPPED: bash harness/bin/batch.sh fix <crit> \"what is wrong\". Every row SHIPPED (or accepted by the user): bash harness/bin/batch.sh close --pr"
    ;;

  accept)
    final_only; _need criteria_lines accepted
    echo "Only the user may accept a difference from the spec. An AI runs this only when the user said so, in words, in this session."
    c="${1:-}"; why="${2:-}"
    [ -n "$c" ] && [ -n "$why" ] || die 'usage: batch.sh accept <crit> "why the difference is fine" (the user only)'
    _crit_ok "$c" || die "$c is not a criterion: F<id>.<n>, n counting the feature's criteria from 1 (bash harness/bin/batch.sh final lists them)."
    why="$(printf '%s' "$why" | tr '\n\r\t' '   ' | sed -e 's/^ *//' -e 's/ *$//')"
    [ "${#why}" -ge 10 ] || die "say why in at least 10 characters."
    accepted "$c" && die "$c is accepted already (harness/progress/accepted.tsv)."
    printf '%s\t%s\t%s\n' "$c" "$(now)" "$why" >> "$ACCEPTED"
    dec="$HARNESS_DIR/memory/decisions.md"; [ -f "$dec" ] || printf '# Decisions\n\n' > "$dec"
    printf -- '- %s %s Accepted by the user: criterion %s ships as it is. Why: %s\n' "$(today)" "${c%%.*}" "$c" "$why" >> "$dec"
    score accept "${c%%.*}" "$c"; log_event final_accept "$c"
    echo "Recorded: $c is accepted (harness/progress/accepted.tsv, harness/memory/decisions.md)."
    ;;

  fix)
    final_only; _need criteria_lines
    c="${1:-}"; txt="${2:-}"
    [ -n "$c" ] && [ -n "$txt" ] || die 'usage: batch.sh fix <crit> "what is wrong (from the final check)"'
    [ "$INT_ON" = "yes" ] || die "no integration branch is open."
    _crit_ok "$c" || die "$c is not a criterion: F<id>.<n>, n counting the feature's criteria from 1 (bash harness/bin/batch.sh final lists them)."
    fid="${c%%.*}"; txt="$(printf '%s' "$txt" | tr '\n\r\t' '   ')"
    question_open "$fid" && die "$fid waits on the user: $(question_text "$fid"). Record the answer first: bash harness/bin/feature.sh answer $fid \"...\""
    s="$(lesson_due)"; [ -z "$s" ] || die "a lesson is due ($s): record it first: bash harness/bin/learn.sh --cause <tag> \"...\""
    mx="${MAX_FIX_ROUNDS:-2}"; case "$mx" in ""|*[!0-9]*) mx=2;; esac
    # Each answer the user gave to an earlier "rounds used up" question for this criterion allows MAX_FIX_ROUNDS more.
    more=0; for f in "$HARNESS_DIR"/progress/archive/question_"$fid"_*.md; do [ -f "$f" ] && tr -d '\r' < "$f" | grep -qxF "Criterion: $c" && more=$(( more + 1 )); done
    lim=$(( mx * (more + 1) )); _rounds "$c"; k="$REPLY"
    if [ "$k" -ge "$lim" ]; then
      q="criterion $c still fails the final check after $k fix rounds (MAX_FIX_ROUNDS=$mx). Latest finding: $txt. Fix it another way, accept the difference (bash harness/bin/batch.sh accept $c \"why\"), or change the spec?"
      _title "$fid"
      { printf '# Question for the user\n\nFeature: %s — %s\nAsked: %s\nLayer: -\nCriterion: %s\n' "$fid" "$REPLY" "$(today)" "$c"
        printf 'Question: %s\n' "$q"; } > "$(question_file "$fid")"
      score ask "$fid" "$q"; log_event feature_ask "$fid $q"
      echo "batch.sh fix refused: $c has had $k fix rounds (MAX_FIX_ROUNDS=$mx in harness/config.sh). It waits on the user now: harness/progress/question_$fid.md. Once answered: bash harness/bin/feature.sh answer $fid \"...\"" >&2
      exit 1
    fi
    n=1; [ -f "$FINDINGS" ] && n="$(awk -F '\t' '$1 ~ /^[0-9]+$/ && $1 + 0 > m { m = $1 + 0 } END { print m + 1 }' "$FINDINGS")"
    base="$(git -C "$WD" rev-parse --verify -q HEAD)"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$n" "$c" "$(now)" "${base:-none}" open "$txt" >> "$FINDINGS"
    score finding "$fid" "$c #$n"; log_event final_finding "$c #$n"
    printf '%s finding #%s %s\n' "$fid" "$n" "$c" > "$LESSON_DUE"
    echo "Finding $n recorded for $c (fix round $(( k + 1 )) of $lim)."
    echo "Next: record its root cause: bash harness/bin/learn.sh --cause <tag> \"...\"."
    echo "Then the builder (harness/roles/implementer.md; $(model_line "$fid" implementer)) fixes only this in .worktrees/_pr, without committing; then: bash harness/bin/batch.sh fixed $n"
    ;;

  fixed)
    final_only
    n="${1:-}"; case "$n" in ""|*[!0-9]*) die "usage: batch.sh fixed <n> (the finding's number)";; esac
    [ "$INT_ON" = "yes" ] || die "no integration branch is open."
    _finding "$n"; [ -n "$FN_CRIT" ] || die "no finding $n (harness/progress/findings.tsv)."
    [ "$FN_STATUS" = "open" ] || die "finding $n is $FN_STATUS already. The reviewer re-checks it: bash harness/bin/batch.sh refix $n"
    git -C "$WD" rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1 && die ".worktrees/_pr is in the middle of a merge: resolve and commit it first."
    [ "$(git -C "$WD" symbolic-ref --short -q HEAD)" = "$IB" ] || die ".worktrees/_pr is not on the integration branch $IB: nothing was committed."
    # Only the integration folder's project files: never the harness state, never instruction or agent files,
    # never the approved checks (harness/checks.tsv, global-checks.tsv: only the user changes them).
    files=""; raw=""; inst=""; skip=""
    while IFS= read -r -d '' ent; do
      if [ -n "$skip" ]; then skip=""; continue; fi
      xy="${ent%"${ent#??}"}"; f="${ent#???}"
      case "$xy" in R*|C*) skip="yes";; esac
      instate="no"; for s in $STATE_PATHS; do case "$f" in "$s"|"$s"/*) instate="yes";; esac; done
      [ "$instate" = "yes" ] && continue
      shopt -s nocasematch
      case "/$f" in */AGENTS.md|*/CLAUDE.md|*/CLAUDE.local.md|/.claude/*|/harness/roles/*|/harness/skills/*|/harness/bin/*|/harness/hooks/*|/harness/checks.tsv|/harness/global-checks.tsv)
        shopt -u nocasematch; inst="$inst    $f$NL"; continue;; esac
      shopt -u nocasematch
      files="$files    $f$NL"; raw="$raw$f$NL"
    done < <(git -C "$WD" -c core.quotePath=false status --porcelain -z --untracked-files=all --no-renames 2>/dev/null)
    [ -z "$inst" ] || die "instruction, agent or check files changed in .worktrees/_pr (AGENTS.md, CLAUDE.md, .claude/, harness/roles/, skills/, bin/, hooks/, checks.tsv, global-checks.tsv). A fix never commits them; nothing was committed. The user decides what to do with them:$NL${inst%"$NL"}"
    [ -n "$files" ] || die "nothing changed in .worktrees/_pr: the builder fixes finding $n there first, without committing ($FN_CRIT: $FN_TEXT)."
    git -C "$WD" add -A -- . $(state_pathspec) || die "git add failed in .worktrees/_pr; nothing was committed."
    git -C "$WD" diff --cached --quiet && die "nothing to commit in .worktrees/_pr for finding $n."
    hx_git -C "$WD" commit -q -m "fix $FN_CRIT: finding $n" || die "git commit failed in .worktrees/_pr (is your git user.name / user.email set? the author is you)."
    sha="$(git -C "$WD" rev-parse --verify -q HEAD)"
    hi=""; [ -f "$HARNESS_DIR/roles/security-reviewer.md" ] && _files_high "$raw" && hi=" high"
    awk -v n="$n" -v s="fixed $sha$hi" 'BEGIN { FS = OFS = "\t" } { sub(/\r$/, "") } $1 == n && $5 == "open" { $5 = s } { print }' "$FINDINGS" > "$FINDINGS.tmp" \
      && mv "$FINDINGS.tmp" "$FINDINGS" || die "could not mark finding $n as fixed in harness/progress/findings.tsv (the fix is committed as $sha)."
    log_event final_fixed "$FN_CRIT #$n $sha"
    echo "Committed the fix of finding $n ($FN_CRIT) on $IB as $(git -C "$WD" rev-parse --short HEAD):"
    printf '%s' "$files"
    echo "Next: the reviewer re-checks only this finding: bash harness/bin/batch.sh refix $n"
    [ -z "$hi" ] || echo "The fix reaches a HIGH_RISK path: the security-reviewer reviews the same diff and writes harness/progress/security-reviewer_fix$n.md (\"Verdict: PASS\"); close --pr waits for it."
    ;;

  refix)
    # Read-only: the finding, its fix and the tests it touches. Nothing else is reviewed again.
    final_only; _need criteria_lines
    n="${1:-}"; case "$n" in ""|*[!0-9]*) die "usage: batch.sh refix <n> (the finding's number)";; esac
    _finding "$n"; [ -n "$FN_CRIT" ] || die "no finding $n (harness/progress/findings.tsv)."
    case "$FN_STATUS" in "fixed "*) sha="${FN_STATUS#fixed }"; sha="${sha% high}";; *) die "finding $n is not fixed yet: the builder fixes it in .worktrees/_pr, then: bash harness/bin/batch.sh fixed $n";; esac
    _commit_ok "$sha" && _commit_ok "$FN_BASE" || die "the commits of finding $n ($FN_BASE..$sha) are gone (a rebase?): the reviewer checks $FN_CRIT again in full (bash harness/bin/batch.sh final)."
    _crits "${FN_CRIT%%.*}"; t=""; r="$CRIT_LINES"
    while [ -n "$r" ]; do l="${r%%"$NL"*}"; r="${r#*"$NL"}"; [ "${l%%$'\t'*}" = "$FN_CRIT" ] && t="${l#*$'\t'}"; done
    echo "Re-check of finding $n only. Rewrite only the row of $FN_CRIT in harness/progress/final_check.md and its Verdict line; leave every other row as it is. No test run here: close --pr runs the tests once."
    case "$FN_STATUS" in *" high") echo "This fix reaches a HIGH_RISK path: the security-reviewer (harness/roles/security-reviewer.md; $(model_line "${FN_CRIT%%.*}" security-reviewer)) reviews this diff too and writes harness/progress/security-reviewer_fix$n.md ending with \"Verdict: PASS\". close --pr waits for it.";; esac
    echo "Criterion $FN_CRIT: ${t:-(not found in harness/features.json)}"
    echo "Finding $n: $FN_TEXT"
    echo "The fix (git diff $FN_BASE $sha):"
    git -C "$PROJECT_DIR" -c core.quotePath=false diff --stat=200 "$FN_BASE" "$sha" -- . $(state_pathspec)
    git -C "$PROJECT_DIR" -c core.quotePath=false diff "$FN_BASE" "$sha" -- . $(state_pathspec)
    # Affected tests: test files the fix changed, and test files that name a changed file.
    tests=""
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      case "$f" in *test*|*spec*|*__tests__*) tests="$tests$f$NL"; continue;; esac
      b="${f##*/}"; [ "${#b}" -ge 3 ] || continue; s="${b%.*}"; [ "${#s}" -lt 3 ] || b="$s"
      while IFS= read -r g; do [ -n "$g" ] && tests="$tests${g#"$sha":}$NL"; done \
        < <(git -C "$PROJECT_DIR" -c core.quotePath=false grep -l -F -e "$b" "$sha" -- '*test*' '*spec*' 2>/dev/null)
    done < <(git -C "$PROJECT_DIR" -c core.quotePath=false diff --name-only --no-renames "$FN_BASE" "$sha" -- . $(state_pathspec) 2>/dev/null)
    echo "Affected tests (read them; do not run the suite):"
    if [ -n "$tests" ]; then printf '%s' "$tests" | LC_ALL=C sort -u | sed 's/^/  /'
    else echo "  none found (no test file changed or names a changed file)"; fi
    ;;

  sync)
    final_only
    [ "$INT_ON" = "yes" ] || die "no integration branch is open: nothing to sync."
    [ -n "$IUB" ] && git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$IUB" || die "the branch the integration branch was made from (${IUB:-unknown}) is gone."
    git -C "$WD" rev-parse -q --verify MERGE_HEAD >/dev/null 2>&1 && die ".worktrees/_pr is in the middle of a merge: resolve the conflicts there and commit (git -C \"$WD\" commit)."
    [ -z "$(git -C "$WD" status --porcelain --untracked-files=no -- . $(state_pathspec) 2>/dev/null)" ] \
      || die ".worktrees/_pr has uncommitted changes: commit a finding's fix first (bash harness/bin/batch.sh fixed <n>), or the user decides."
    if git -C "$PROJECT_DIR" merge-base --is-ancestor "$IUB" "$IB" 2>/dev/null; then echo "The integration branch $IB already holds $IUB: nothing to bring in."; exit 0; fi
    if mout="$(hx_git -C "$WD" merge --no-edit -q "$IUB" 2>&1)"; then
      log_event final_sync "$IB clean"
      echo "Brought $IUB into $IB (no conflicts). Tasks in progress: bash harness/bin/feature.sh sync <id>. The final check report is older than this commit now: the reviewer checks again (bash harness/bin/batch.sh final)."
    else
      log_event final_sync "$IB conflict"
      cf="$(git -C "$WD" -c core.quotePath=false diff --name-only --diff-filter=U 2>/dev/null)"
      if [ -n "$cf" ]; then echo "Conflicts in .worktrees/_pr:"; printf '%s\n' "$cf" | sed 's/^/  /'
      else printf '%s\n' "$mout" | tail -n 10; fi
      echo "Resolve them there and commit (git -C \"$WD\" commit), then: bash harness/bin/batch.sh final"
      exit 1
    fi
    ;;

  *) die "unknown command '$cmd' (status | scouts | plan | check | review | docs | close | final | fix | fixed | refix | accept | sync | cleanup)";;
esac
