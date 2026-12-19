#!/usr/bin/env bash
# harness/bin/batch.sh — team mode (PARALLEL above 1): run features side by side without collisions.
#   batch.sh                  what is open, parked and ready, and the next step
#   batch.sh scouts [id ...]  ready features that need a scout report, with the scout's model
#   batch.sh plan             write harness/progress/batch.md from the scout reports (a fixed rule)
#   batch.sh check            refuse the plan unless every collision rule holds; then record it
#   batch.sh close            after the documentation pass: commit the docs, archive the plan
# The leader reads harness/roles/leader.md ("Team mode") for the whole cycle.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
. "$(dirname "${BASH_SOURCE[0]}")/teamlib.sh"

die() { echo "batch.sh: $1" >&2; exit 1; }
cmd="${1:-status}"; [ $# -gt 0 ] && shift
msg="$(features_valid)" || die "$msg"
if ! team_on; then
  [ "$cmd" = "status" ] && { echo "Team mode is off (PARALLEL=$PARALLEL in harness/config.sh): features run one at a time with feature.sh."; exit 0; }
  die "team mode is off (PARALLEL=$PARALLEL in harness/config.sh). Features run one at a time with feature.sh."
fi
case "$cmd" in plan|check|close) state_lock;; esac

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
has_scout() { [ -f "$HARNESS_DIR/progress/scout_$1.md" ]; }
last_of_docs() { [ -f "$SCORES" ] || return 0; tr -d '\r' < "$SCORES" | awk -F '\t' -v id="$1" '$3 == id { if ($2 == "start") v = ""; else if ($2 == "docs") v = $4 } END { print v }'; }   # its docs record since its start
in_list() { case " $2 " in *" $1 "*) return 0;; esac; return 1; }
STATE_ENTRIES="harness/features.json harness/progress/ harness/memory/ harness/docs/requirements.md"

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
    set -- $rd
    if [ -n "$b" ]; then
      _batch_tasks; bt="$REPLY"; open=""; ndone=0
      for i in $bt; do _st "$i"; case "$REPLY" in in_progress) open="$open $i";; pending) is_parked "$i" || open="$open $i";; done) ndone=$(( ndone + 1 ));; esac; done
      if [ -n "$open" ]; then echo "Next: start or finish the batch's tasks ($open ); then the documentation pass; then: bash harness/bin/batch.sh close"
      elif [ "$ndone" -gt 0 ]; then
        echo "Next: the documentation pass. Run the documenter (harness/roles/documenter.md; $(model_line "" documenter)); it writes harness/progress/documenter_$b.md. Then: bash harness/bin/batch.sh close"
        for i in $bt; do rec="$(last_of_docs "$i")"; case "$rec" in batch\ *) echo "Left to the pass: $i: ${rec#batch }";; esac; done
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
    taken=""; highs=""; later=""
    for i in $FIDS; do
      _st "$i"; [ "$REPLY" = pending ] || continue
      if question_open "$i"; then later="$later- $i — waits on the user$NL"; continue; fi
      _deps_open "$i"; if [ -n "$REPLY" ]; then later="$later- $i — comes after $REPLY$NL"; continue; fi
      has_scout "$i" || { later="$later- $i — no scout report (bash harness/bin/batch.sh scouts)$NL"; continue; }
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
        printf '\n## %s — %s\nRisk: %s\nFence:\n' "$i" "$REPLY" "$rk"
        { _scout "$i" Touches list; printf '%s' "$REPLY"; branch_files "$i"; printf '%s' "$own"; } | LC_ALL=C sort -u | sed 's/^/- /'
        _scout "$i" Shared list; sh="${REPLY%"$NL"}"; sh="${sh//"$NL"/ }"   # inline words or a "- x" list
        printf 'Shared: %s\n' "$sh"
        [ -z "$left" ] || printf 'Left to the documentation pass (another task or a SHARED_FILES path has them; when done: feature.sh docs %s batch "..."): %s\n' "$i" "$left"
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
      has_scout "$i" || prob "$i has no scout report (harness/progress/scout_$i.md)"
      if has_scout "$i"; then   # a risk that does not read as low, medium or high is not guessed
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
    if [ -n "$probs" ]; then printf 'batch.sh check refused %s:\n%s' "${bid:-the plan}" "$probs" >&2; exit 1; fi
    if [ "$recheck" = "yes" ]; then
      base="$BREC_BASE"; ids="$BREC_IDS"
      for i in $tasks; do in_list "$i" "$first" || ids="$ids,$i"; done   # a task accepted in a freed seat joins the batch
    else base="$(git_head)"; ids="${tasks// /,}"; fi
    printf '%s %s %s %s %s\n' "$bid" "$(batch_checksum)" "${base:-none}" "$(epoch)" "$ids" > "$BATCHREC"
    score batch_check "$bid" "$tasks"; log_event batch_check "$bid $tasks"
    echo "Batch $bid checked:$active. Start its tasks (at the same time is fine): bash harness/bin/feature.sh start <id>"
    for i in $active; do printf '  %s implementer: ' "$i"; model_line "$i" implementer; done
    set -- $active
    while [ $# -gt 1 ]; do
      a="$1"; shift
      for o in "$@"; do
        _serial_both "$a" "$o" plan || continue
        for s in $REPLY; do echo "  $a and $o both use $s: its runs queue, one at a time (bash harness/bin/feature.sh serial <id> $s -- <command>)"; done
      done
    done
    ;;

  close)
    # After the documenter's pass: commit the shared documents, archive the plan, end the batch.
    _batch_rec; bid="$BREC_ID"
    [ -n "$bid" ] || die "no batch is open (batch.sh check opens one)."
    probs=""; prob() { probs="$probs  - $1$NL"; }
    _batch_tasks; tasks="$REPLY"; donel=""
    for i in $tasks; do
      _st "$i"
      case "$REPLY" in in_progress) prob "$i is in progress: finish it (done) or park it first";; done) donel="$donel $i";; esac
    done
    rep="$HARNESS_DIR/progress/documenter_$bid.md"
    if [ -f "$BATCHDONE" ]; then
      if [ ! -f "$rep" ]; then prob "no documenter report: harness/progress/documenter_$bid.md (harness/roles/documenter.md), ending with \"Verdict: PASS\""
      elif [ "$BATCHDONE" -nt "$rep" ]; then prob "harness/progress/documenter_$bid.md is older than the last task finished: run the documenter again"
      elif [ "$(report_verdict "$rep")" != "PASS" ]; then prob "harness/progress/documenter_$bid.md has no \"Verdict: PASS\" (fix its findings, then run it again)"
      fi
    fi
    # Documents the tasks left to this pass (feature.sh docs <id> batch ...) must have changed since
    # the batch was checked, or the report says why not: "Unchanged: <document> — why".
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
    for i in $donel; do
      rec="$(last_of_docs "$i")"
      case "$rec" in batch\ *) ;; *) continue;; esac
      for d in ${rec#batch }; do
        case "$NL$unch" in *"$NL$d$NL"*) continue;; esac
        ch="$(git -C "$PROJECT_DIR" -c core.quotePath=false diff --name-only "$BREC_BASE" -- "$d" 2>/dev/null)"
        [ -n "$ch" ] || git -C "$PROJECT_DIR" cat-file -e "$BREC_BASE:$d" 2>/dev/null || { [ -f "$PROJECT_DIR/$d" ] && ch="new"; }
        [ -n "$ch" ] || prob "$d was left to this pass by $i but has not changed since the batch was checked. Update it, or add to the report: Unchanged: $d — why"
      done
    done
    # Only documentation is committed here; any other change is the user's to decide.
    docs=""; other=""; inst=""; skip=""
    set -f   # DOC_PATHS holds patterns such as *.md: never expand them against the current folder
    while IFS= read -r -d '' ent; do
      if [ -n "$skip" ]; then skip=""; continue; fi
      xy="${ent%"${ent#??}"}"; f="${ent#???}"
      case "$xy" in R*|C*) skip="yes";; esac
      instate="no"; for s in $STATE_PATHS; do case "$f" in "$s"|"$s"/*) instate="yes";; esac; done
      [ "$instate" = "yes" ] && continue
      # Instruction and agent files change what every AI session does: never part of this commit.
      shopt -s nocasematch
      case "/$f" in */AGENTS.md|*/CLAUDE.md|*/CLAUDE.local.md|/.claude/*|/harness/roles/*|/harness/skills/*|/harness/bin/*|/harness/hooks/*)
        shopt -u nocasematch; inst="$inst    $f$NL"; continue;; esac
      shopt -u nocasematch
      isdoc="no"; for e in $DOC_PATHS; do covers "$e" "$f" && { isdoc="yes"; break; }; done
      if [ "$isdoc" = "yes" ]; then docs="$docs$f$NL"; else other="$other    $f$NL"; fi
    done < <(git -C "$PROJECT_DIR" -c core.quotePath=false status --porcelain -z --untracked-files=all --no-renames 2>/dev/null)
    set +f
    [ -z "$inst" ] || prob "instruction or agent files changed (AGENTS.md, CLAUDE.md, .claude/, harness/roles/, skills/, bin/, hooks/). The documentation pass never commits them; the user decides what to do with them:$NL${inst%"$NL"}"
    [ -z "$other" ] || prob "changes that are not documentation (DOC_PATHS=\"$DOC_PATHS\"); the user decides what to do with them:$NL${other%"$NL"}"
    if [ -n "$probs" ]; then printf 'batch.sh close refused %s:\n%s' "$bid" "$probs" >&2; exit 1; fi
    committed="no documentation changes to commit"
    if [ -n "$docs" ]; then
      set --; r="$docs"; while [ -n "$r" ]; do set -- "$@" "${r%%"$NL"*}"; r="${r#*"$NL"}"; done
      git -C "$PROJECT_DIR" add -A -- "$@" && hx_git -C "$PROJECT_DIR" commit -q -m "harness: documentation pass for batch $bid" -- "$@" \
        || die "git commit of the documentation failed; nothing was archived. Is your git user.name / user.email set?"
      committed="committed the documentation pass as $(git -C "$PROJECT_DIR" rev-parse --short HEAD): $*"
    fi
    mkdir -p "$HARNESS_DIR/progress/archive"
    mv "$BATCH" "$HARNESS_DIR/progress/archive/batch_$bid.md"
    [ -f "$rep" ] && mv "$rep" "$HARNESS_DIR/progress/archive/"
    for i in $donel; do [ -f "$HARNESS_DIR/progress/scout_$i.md" ] && mv "$HARNESS_DIR/progress/scout_$i.md" "$HARNESS_DIR/progress/archive/scout_${i}_$bid.md"; done
    rm -f "$BATCHREC" "$BATCHDONE"
    score batch_close "$bid" "done:${donel:- none}"; log_event batch_close "$bid"
    echo "Closed batch $bid: $committed. The plan is in harness/progress/archive/batch_$bid.md."
    echo "Next: bash harness/bin/batch.sh (plan the next batch)."
    ;;

  *) die "unknown command '$cmd' (status | scouts | plan | check | close)";;
esac
