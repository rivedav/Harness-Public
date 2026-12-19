#!/usr/bin/env bash
# harness/bin/teamlib.sh — team mode helpers: paths, scout reports, the batch plan,
# claims, risk and model rungs. Sourced after lib.sh; not run directly.
# Speed: Git Bash on Windows pays tens of milliseconds for every process it starts, so these
# helpers parse in bash itself. A name starting with _ returns its result in REPLY (no subshell);
# the plain names print it, for scripts and tests.

BATCH="$HARNESS_DIR/progress/batch.md"          # the batch plan: batch.sh plan writes it, the leader edits it
BATCHREC="$HARNESS_DIR/progress/.batch"          # the checked batch: <id> <plan cksum> <base sha> <epoch> <ids at first check>
BATCHDONE="$HARNESS_DIR/progress/.batch_done"    # touched each time a task of the open batch is done
team_on() { [ "${PARALLEL:-1}" -gt 1 ]; }
CR=$'\r'; NL=$'\n'; _BT='`'; _BS='\'
_safe_id() { case "$1" in ""|*[!A-Za-z0-9_]*) return 1;; esac; return 0; }   # usable in a variable name

# ---- paths: an entry ending in / is a folder; one with * ? or [ is a shell pattern; else one file ----
_np() { # <path> -> REPLY: CR and backticks dropped, \ -> /, trimmed, no leading ./
  local p="$1"
  p="${p//"$CR"/}"; p="${p//"$_BT"/}"; p="${p//"$_BS"//}"
  p="${p#"${p%%[![:space:]]*}"}"; p="${p%"${p##*[![:space:]]}"}"
  REPLY="${p#./}"
}
norm_path() { _np "$1"; printf '%s' "$REPLY"; }
is_pattern() { case "$1" in *'*'*|*'?'*|*'['*) return 0;; esac; return 1; }
_cb() { # <entry> -> REPLY: a pattern's fixed folder ("" = it can match anywhere); else the entry
  REPLY="$1"
  if is_pattern "$1"; then REPLY="${1%%[*?[]*}"; case "$REPLY" in */*) REPLY="${REPLY%/*}/";; *) REPLY="";; esac; fi
}
claim_base() { _cb "$1"; echo "$REPLY"; }
# covers <entry> <path> — the entry includes that path.
covers() {
  case "$1" in */) case "$2" in "$1"*) return 0;; esac; return 1;; esac
  if is_pattern "$1"; then case "$2" in $1) return 0;; esac; return 1; fi
  [ "$1" = "$2" ]
}
# overlaps <a> <b> — two entries can name the same file (patterns count as their whole folder).
overlaps() {
  local a b; _cb "$1"; a="$REPLY"; _cb "$2"; b="$REPLY"
  { [ -z "$a" ] || [ -z "$b" ]; } && return 0
  case "$a" in */) case "$b" in "$a"*) return 0;; esac;; esac
  case "$b" in */) case "$a" in "$b"*) return 0;; esac;; esac
  [ "$a" = "$b" ]
}
is_token() { case "$1" in */*|*.*) return 1;; esac; return 0; }   # a resource name, not a path
# _docname <name> -> REPLY: the project path of a document named in "feature.sh docs <id> batch" or
# in an "Unchanged:" line, the same in both. Without .md it is a harness document (architecture,
# specs/F003). A bare name.md is the root document only when the root has a file of exactly that
# name, letter case included (on Windows INDEX.md must not become harness/docs/index.md), else
# the harness document. A path with / stays a project path unless only harness/docs/<path> exists.
_docname() {
  local n f nog=""
  _np "$1"; n="$REPLY"
  n="${n#"${n%%[!*_]*}"}"; n="${n%"${n##*[!*_,;:]}"}"   # **name**, name: and name, as written in reports
  case "$n" in
    harness/docs/*) ;;
    *.md)
      case "$n" in
        */*) [ -e "$PROJECT_DIR/$n" ] || [ ! -e "$HARNESS_DIR/docs/$n" ] || n="harness/docs/$n";;
        *) case $- in *f*) nog=1; set +f;; esac
           for f in "$PROJECT_DIR"/*.md; do [ "${f##*/}" = "$n" ] && break; f=""; done
           [ -n "$nog" ] && set -f
           [ -n "$f" ] || n="harness/docs/$n";;
      esac;;
    *) n="harness/docs/$n";;
  esac
  case "$n" in *.md) ;; *) n="$n.md";; esac
  REPLY="$n"
}
_words() { # <text> -> REPLY: its words (split on spaces, tabs and commas), one per line; no glob expansion
  local r="$1" w out=""
  r="${r//,/ }"; r="${r//	/ }"
  while :; do r="${r#"${r%%[! ]*}"}"; [ -n "$r" ] || break; w="${r%% *}"; r="${r#"$w"}"; out="$out$w$NL"; done
  REPLY="$out"
}
_none() { case "$1" in ""|none|None|NONE|"(none)"|-) return 0;; esac; return 1; }
_word1() { local w="${1#"${1%%[[:alpha:]]*}"}"; REPLY="${w%%[![:alpha:]]*}"; }   # the first word (letters only)
first_word_lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -nE 's/^[^a-z]*([a-z]+).*$/\1/p'; }

# ---- markdown reports: "Key: value" lines and "- item" lists (CR, ** and _ decoration ignored) ----
_sec_id() { # "## F017 — title" -> REPLY=F017 ("" when the heading names no feature)
  local s="${1#\#\# }" n
  case "$s" in F[0-9]*) n="${s#F}"; REPLY="F${n%%[!0-9]*}";; *) REPLY="";; esac
}
_strip_notes() { # <text> -> REPLY: without " — note", " – note" and "(notes)", as reports add them
  local t="$1"
  t="${t%% — *}"; t="${t%% – *}"
  while :; do case "$t" in *"("*")"*) t="${t%%(*} ${t#*)}";; *) break;; esac; done
  REPLY="${t%%(*}"
}
_is_key() { # <text>: "Key:" or "Key: value" (letters and spaces before the colon), decoration ignored
  local t="${1#"${1%%[!*_]*}"}" k
  k="${t%%:*}"; [ "$k" != "$t" ] && [ -n "$k" ] || return 1
  case "$k" in *[!A-Za-z\ ]*) return 1;; esac
  case "${t#*:}" in ""|" "*|"*"*|"_"*) return 0;; esac
  return 1
}
_md_item() { _strip_notes "$1"; _np "$REPLY"; _none "$REPLY" || out="$out$REPLY$NL"; }
# _md_get <file> <section> <Key> field|list -> REPLY. Section "" = the whole file, else the
# "## <id> ..." section of that feature. field: the first "Key: value", trimmed. list: the items
# under "Key:" ("- x" or "* x" lines, and words on the Key line), normalised, one per line;
# blank lines inside the list are skipped and "none" is no item.
_md_get() {
  local file="$1" sec="$2" key="$3" mode="$4" line s r in=1 inl="" out=""
  REPLY=""
  [ -f "$file" ] || return 0
  [ -n "$sec" ] && in=""
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%"$CR"}"
    if [ -n "$sec" ]; then
      case "$line" in "## "*)
        _sec_id "$line"
        if [ "$REPLY" = "$sec" ]; then in=1; inl=""; continue; fi
        [ -n "$in" ] && break
        continue;;
      esac
      [ -n "$in" ] || continue
    fi
    if [ -n "$inl" ]; then
      case "$line" in *[![:space:]]*) ;; *) continue;; esac
      s="${line#"${line%%[![:space:]]*}"}"
      case "$s" in [-*][[:space:]]*) s="${s#?}"; s="${s#"${s%%[![:space:]]*}"}"; _is_key "$s" && break; _md_item "$s"; continue;; esac
      break   # a bulleted "- Docs:" or any other line ends the list
    fi
    s="${line#"${line%%[!*_ -]*}"}"   # "- **Risk:** high" is the key Risk too
    case "$s" in "$key:"*) ;; *) continue;; esac
    r="${s#"$key:"}"; r="${r#"${r%%[!*_ ]*}"}"; r="${r#"${r%%[![:space:]]*}"}"; r="${r%"${r##*[![:space:]]}"}"
    [ "$mode" = field ] && { REPLY="$r"; return 0; }
    inl=1
    if [ -n "$r" ]; then
      _strip_notes "$r"; _words "$REPLY"; s="$REPLY"
      while [ -n "$s" ]; do _md_item "${s%%"$NL"*}"; s="${s#*"$NL"}"; done
    fi
  done < "$file"
  REPLY="$out"
}
scout_file() { echo "$HARNESS_DIR/progress/scout_$1.md"; }
_scout() { _md_get "$HARNESS_DIR/progress/scout_$1.md" "" "$2" "$3"; }
scout_field() { _scout "$1" "$2" field; [ -n "$REPLY" ] && printf '%s\n' "$REPLY"; return 0; }
scout_list() { _scout "$1" "$2" list; printf '%s' "$REPLY"; }
_scout_questions() { # <id> -> REPLY: the scout's open questions ("" when it has none)
  local q t
  _scout "$1" Questions field; q="$REPLY"
  if [ -z "$q" ]; then _scout "$1" Questions list; q="${REPLY%"$NL"}"; q="${q//"$NL"/; }"; fi   # a "- question" list
  # No question only when the whole answer says so ("None.", "None — the criteria cover it");
  # "No rule documented for the refund window: which applies?" is a question.
  _strip_notes "$q"; t="${REPLY//[*_]/}"; t="${t#"${t%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:].!]}"}"
  shopt -s nocasematch
  case "$t" in ""|none|no|nothing|n/a|-|"(none)"|"no questions") q="";; esac
  shopt -u nocasematch; REPLY="$q"
}

# ---- the batch plan (progress/batch.md): "# Batch B001", one "## F017 — title" section per task,
# then "## Later". A section has Risk:, Fence: (a list), Shared: and Brief: ----
_batch_id() {
  local line; REPLY=""
  [ -f "$BATCH" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in "# Batch B"[0-9]*) line="${line#\# Batch B}"; REPLY="B${line%%[!0-9]*}"; return 0;; esac
  done < "$BATCH"
}
batch_plan_id() { _batch_id; [ -n "$REPLY" ] && echo "$REPLY"; return 0; }
_batch_tasks() { # REPLY: the ids of the "## F..." sections before "## Later", space-separated
  local line out=""; REPLY=""
  [ -f "$BATCH" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in "## Later"*) break;; "## F"[0-9]*) _sec_id "$line"; out="$out $REPLY";; esac
  done < "$BATCH"
  REPLY="${out# }"
}
batch_tasks() { local i; _batch_tasks; for i in $REPLY; do echo "$i"; done; }
batch_has() { _batch_tasks; case " $REPLY " in *" $1 "*) return 0;; esac; return 1; }   # listed in batch.md (checked or not)
plan_field() { _md_get "$BATCH" "$1" "$2" field; [ -n "$REPLY" ] && printf '%s\n' "$REPLY"; return 0; }
plan_list() { _md_get "$BATCH" "$1" "$2" list; printf '%s' "$REPLY"; }
_plan_brief() { # <id> -> REPLY: the non-blank lines from "Brief:" to the end of the task's section
  local line s in="" f="" out=""; REPLY=""
  [ -f "$BATCH" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%"$CR"}"
    case "$line" in "## "*) _sec_id "$line"; if [ "$REPLY" = "$1" ]; then in=1; f=""; continue; fi; [ -n "$in" ] && break; continue;; esac
    [ -n "$in" ] || continue
    if [ -z "$f" ]; then
      s="${line#"${line%%[!*_ -]*}"}"
      case "$s" in "Brief:"*) f=1; s="${s#Brief:}"; line="${s#"${s%%[!*_ ]*}"}";; *) continue;; esac
    fi
    case "$line" in *[![:space:]]*) out="$out$line$NL";; esac
  done < "$BATCH"
  REPLY="$out"
}
batch_checksum() { tr -d '\r' < "$BATCH" 2>/dev/null | cksum | cut -d ' ' -f 1; }
_batch_rec() { # sets BREC_ID BREC_SUM BREC_BASE BREC_AT BREC_IDS from progress/.batch
  BREC_ID="" BREC_SUM="" BREC_BASE="" BREC_AT="" BREC_IDS=""
  [ -f "$BATCHREC" ] && IFS=' ' read -r BREC_ID BREC_SUM BREC_BASE BREC_AT BREC_IDS < "$BATCHREC"
  BREC_IDS="${BREC_IDS%"$CR"}"; return 0
}
batch_rec() { _batch_rec; case "$1" in 1) echo "$BREC_ID";; 2) echo "$BREC_SUM";; 3) echo "$BREC_BASE";; 4) echo "$BREC_AT";; 5) echo "$BREC_IDS";; esac; }
batch_open_id() { _batch_rec; [ -n "$BREC_ID" ] && echo "$BREC_ID"; return 0; }
batch_unchanged() { [ -f "$BATCH" ] && _batch_rec && [ -n "$BREC_SUM" ] && [ "$(batch_checksum)" = "$BREC_SUM" ]; }
batch_lists() { _batch_rec; [ -n "$BREC_ID" ] && batch_has "$1"; }   # a task of the open (checked) batch

# ---- claims: what a task may write (paths) and which named resources it uses ----
# is_serial <token> — a name in SERIAL_RESOURCES: its runs queue, so two tasks of a batch may both use it.
_in_words() { # <word> <setting> — one of its words (spaces, tabs or commas between them)
  local l="${2//[,$'\t\n']/ }"
  case "$1" in ""|*[[:space:],]*) return 1;; esac
  case " $l " in *" $1 "*) return 0;; esac; return 1
}
is_serial() { _in_words "$1" "$SERIAL_RESOURCES"; }
# _claims <id> plan|scout -> REPLY: lines p:<path> or t:<resource> (unsorted). Paths: the fence
# (plan) or the scout's Touches, the Shared items that are paths, and every SHARED_FILES entry one of
# them reaches. Resources: Shared items in SERIAL_RESOURCES, and bare names that are no file and not
# in SHARED_FILES (the scout's Shared always counts).
_claims() {
  local id="$1" mode="$2" v sh x e ws items="" out="" sf="$HARNESS_DIR/progress/scout_$1.md"
  if _safe_id "$id"; then eval "v=\${_cl_${mode}_$id+set}"; [ "$v" = set ] && { eval "REPLY=\$_cl_${mode}_$id"; return 0; }; fi
  if [ "$mode" = plan ]; then _md_get "$BATCH" "$id" Fence list; else _md_get "$sf" "" Touches list; fi
  items="$REPLY"; sh=""
  [ "$mode" = plan ] && { _md_get "$BATCH" "$id" Shared list; sh="$REPLY"; }   # inline words or a "- x" list
  _md_get "$sf" "" Shared list; ws="$sh$REPLY"
  while [ -n "$ws" ]; do
    _np "${ws%%"$NL"*}"; ws="${ws#*"$NL"}"
    _none "$REPLY" && continue
    if is_serial "$REPLY" || { is_token "$REPLY" && ! _in_words "$REPLY" "$SHARED_FILES" && [ ! -f "$PROJECT_DIR/$REPLY" ]; }; then out="${out}t:$REPLY$NL"; else items="$items$REPLY$NL"; fi
  done
  _words "$SHARED_FILES"; sh="$REPLY"
  while [ -n "$items" ]; do
    x="${items%%"$NL"*}"; items="${items#*"$NL"}"
    [ -n "$x" ] || continue
    out="${out}p:$x$NL"; ws="$sh"
    while [ -n "$ws" ]; do e="${ws%%"$NL"*}"; ws="${ws#*"$NL"}"; overlaps "$e" "$x" && out="${out}p:$e$NL"; done
  done
  _safe_id "$id" && eval "_cl_${mode}_$id=\$out"
  REPLY="$out"
}
task_claims() { _claims "$1" "$2"; printf '%s' "$REPLY" | LC_ALL=C sort -u; }
# _clash <idA> <idB> plan|scout -> REPLY: the first clash ("e2e-lane", or "src/ / src/a.ts"); 0 when one exists.
# The same resource name is a clash unless it is in SERIAL_RESOURCES (an unknown name blocks).
_clash() {
  local ca cb x y r
  _claims "$1" "$3"; ca="$REPLY"; _claims "$2" "$3"; cb="$REPLY"
  while [ -n "$ca" ]; do
    x="${ca%%"$NL"*}"; ca="${ca#*"$NL"}"; r="$cb"
    while [ -n "$r" ]; do
      y="${r%%"$NL"*}"; r="${r#*"$NL"}"
      case "$x" in
        t:*) [ "$x" = "$y" ] && ! is_serial "${x#t:}" && { REPLY="${x#t:}"; return 0; };;
        p:*) case "$y" in p:*) overlaps "${x#p:}" "${y#p:}" && { REPLY="${x#p:} / ${y#p:}"; return 0; };; esac;;
      esac
    done
  done
  REPLY=""; return 1
}
_serial_both() { # <idA> <idB> plan|scout -> REPLY: the SERIAL_RESOURCES names both claim; 0 when there are some
  local ca cb x out=""
  _claims "$1" "$3"; ca="$REPLY"; _claims "$2" "$3"; cb="$NL$REPLY"
  while [ -n "$ca" ]; do
    x="${ca%%"$NL"*}"; ca="${ca#*"$NL"}"
    case "$x" in t:*) ;; *) continue;; esac
    case "$cb" in *"$NL$x$NL"*) is_serial "${x#t:}" && ! _in_words "${x#t:}" "$out" && out="${out:+$out }${x#t:}";; esac
  done
  REPLY="$out"; [ -n "$out" ]
}
claims_clash() { _clash "$1" "$2" "$3" && { echo "$REPLY"; return 0; }; return 1; }

# ---- progress/scores.tsv, read once: the last "risk" record and the step-ups since start ----
# (score() in lib.sh clears _SC_LOADED, so a record this script writes is seen.)
_SC_LOADED=""; _SC_DATA=""
_score_of() { # <id> -> SC_RISK (first word of its last risk record), SC_STEPS (REJECTs and step-ups since start)
  local x
  if [ -z "$_SC_LOADED" ]; then
    _SC_LOADED=1; _SC_DATA=""
    [ -f "$SCORES" ] && _SC_DATA="$(awk -F '\t' '{ sub(/\r$/, "") } $3 !~ /^F[0-9]+$/ { next }
      $2 == "start" { su[$3] = 0; k[$3] = 1 } $2 == "reject" || $2 == "stepup" { su[$3]++; k[$3] = 1 }
      $2 == "risk" { split($4, w, " "); rr[$3] = w[1]; k[$3] = 1 }
      END { for (i in k) printf " %s:%s:%d", i, ((i in rr) && rr[i] != "" ? rr[i] : "-"), su[i] }' "$SCORES")"
  fi
  SC_RISK=""; SC_STEPS=0
  case "$_SC_DATA " in *" $1:"*) x="${_SC_DATA#* "$1":}"; x="${x%% *}"; SC_RISK="${x%%:*}"; SC_STEPS="${x#*:}";; esac
  [ "$SC_RISK" = "-" ] && SC_RISK=""
  return 0
}
last_risk_record() { _score_of "$1"; [ -n "$SC_RISK" ] && echo "$SC_RISK"; return 0; }
stepups_since_start() { _score_of "$1"; echo "$SC_STEPS"; }

# ---- risk: the highest of the scout report, the plan and the last "feature.sh risk" record ----
_risk_rank() { # <text> -> REPLY 0..3 from its first word (any case)
  _word1 "$1"; shopt -s nocasematch
  case "$REPLY" in low) REPLY=1;; medium) REPLY=2;; high) REPLY=3;; *) REPLY=0;; esac
  shopt -u nocasematch
}
risk_rank() { _risk_rank "$1"; echo "$REPLY"; }
# _wild_reach <claimed path> <patterns, one per line> — a HIGH_RISK pattern without a fixed folder, such as
# */auth/* or *.sql, matches the claimed file, or (for a claimed folder or pattern) the folder itself
# or a tracked file in it. Any letter case.
_wild_reach() {
  local x="$1" p f rc=1 base; local pats; pats=()
  p="$2"; while [ -n "$p" ]; do pats[${#pats[@]}]="${p%%"$NL"*}"; p="${p#*"$NL"}"; done
  case "$x" in */) ;; *) is_pattern "$x" || { [ -d "$PROJECT_DIR/$x" ] && x="$x/"; };; esac
  f="$x"; case "$x" in */) f="$x~";; esac
  shopt -s nocasematch
  for p in "${pats[@]}"; do covers "$p" "$f" && { rc=0; break; }; done
  if [ $rc -ne 0 ] && { is_pattern "$x" || [ "$f" != "$x" ]; }; then
    _cb "$x"; base="${REPLY:-.}"
    while IFS= read -r f; do
      covers "$x" "$f" || continue
      for p in "${pats[@]}"; do case "$f" in $p) rc=0; break 2;; esac; done
    done < <(git -C "$PROJECT_DIR" -c core.quotePath=false ls-files -- ":(icase,literal)$base" 2>/dev/null)
  fi
  shopt -u nocasematch
  return $rc
}
_reaches_high() { # <id>: a claimed path (fence or Touches) reaches a HIGH_RISK path
  local all x hs h fixed="" wild="" v rc=1
  [ -n "$HIGH_RISK" ] || return 1
  if _safe_id "$1"; then eval "v=\${_rh_$1-}"; [ -n "$v" ] && return "$v"; fi
  _words "$HIGH_RISK"; hs="$REPLY"
  while [ -n "$hs" ]; do h="${hs%%"$NL"*}"; hs="${hs#*"$NL"}"; _cb "$h"; if [ -n "$REPLY" ]; then fixed="$fixed$h$NL"; else wild="$wild$h$NL"; fi; done
  _claims "$1" plan; all="$REPLY"; _claims "$1" scout; all="$all$REPLY"
  while [ -n "$all" ] && [ $rc -ne 0 ]; do
    x="${all%%"$NL"*}"; all="${all#*"$NL"}"
    case "$x" in p:*) x="${x#p:}";; *) continue;; esac
    hs="$fixed"
    while [ -n "$hs" ]; do h="${hs%%"$NL"*}"; hs="${hs#*"$NL"}"; overlaps "$h" "$x" && { rc=0; break; }; done
    [ $rc -ne 0 ] && [ -n "$wild" ] && _wild_reach "$x" "$wild" && rc=0
  done
  _safe_id "$1" && eval "_rh_$1=$rc"
  return $rc
}
reaches_high_risk() { _reaches_high "$1"; }
_eff_risk() { # <id> -> REPLY low|medium|high (nothing known = medium)
  local best=0
  _scout "$1" Risk field; _risk_rank "$REPLY"; [ "$REPLY" -gt "$best" ] && best="$REPLY"
  _md_get "$BATCH" "$1" Risk field; _risk_rank "$REPLY"; [ "$REPLY" -gt "$best" ] && best="$REPLY"
  _score_of "$1"; _risk_rank "$SC_RISK"; [ "$REPLY" -gt "$best" ] && best="$REPLY"
  _reaches_high "$1" && best=3
  case "$best" in 1) REPLY=low;; 3) REPLY=high;; *) REPLY=medium;; esac
}
effective_risk() { _eff_risk "$1"; echo "$REPLY"; }
# _risk_conflict <idA> <idB> — 0 = they may not run at the same time: one is high risk, the other not low.
_risk_conflict() {
  local a; _eff_risk "$1"; a="$REPLY"; _eff_risk "$2"
  case "$a $REPLY" in "high low"|"low high") return 1;; *high*) return 0;; esac
  return 1
}

# ---- model rungs (MODEL_LADDER) ----
_ladder() { # [n] -> REPLY: the number of rungs; with n, LAD_MODEL and LAD_EFFORT of rung n (clamped)
  local r i=0 last=""
  for r in $MODEL_LADDER; do i=$(( i + 1 )); { [ -z "$last" ] || [ "$i" -le "${1:-0}" ]; } && last="$r"; done
  REPLY="$i"
  case "$last" in *:*) LAD_MODEL="${last%%:*}"; LAD_EFFORT="${last#*:}";; *) LAD_MODEL="$last"; LAD_EFFORT="";; esac
}
model_rung() { local i=0 r; for r in $MODEL_LADDER; do i=$(( i + 1 )); [ "${r%%:*}" = "$1" ] && { echo "$i"; return; }; done; echo 0; }
_start_rungs() { # RG_WORK: the first rung that is not haiku (none: 1); RG_STRONG: the first that is not haiku,
  # sonnet or inherit (none: the top); RG_CHECK: one above RG_WORK, at most RG_STRONG
  local r i=0; RG_WORK=0; RG_STRONG=0
  for r in $MODEL_LADDER; do
    i=$(( i + 1 )); r="${r%%:*}"
    case "$r" in *haiku*) continue;; esac; [ "$RG_WORK" -eq 0 ] && RG_WORK=$i
    case "$r" in *sonnet*|inherit) continue;; esac; [ "$RG_STRONG" -eq 0 ] && RG_STRONG=$i
  done
  [ "$RG_WORK" -eq 0 ] && RG_WORK=1; [ "$RG_STRONG" -eq 0 ] && RG_STRONG=$i
  RG_CHECK=$(( RG_WORK + 1 )); [ "$RG_CHECK" -gt "$RG_STRONG" ] && RG_CHECK=$RG_STRONG; [ "$RG_CHECK" -lt "$RG_WORK" ] && RG_CHECK=$RG_WORK
  return 0
}
# _rung <id> <role> -> REPLY: the rung its helper runs on.
_rung() {
  local n m top risk
  _ladder; top="$REPLY"; _start_rungs
  case "$2" in
    scout) n=1; [ -f "$HARNESS_DIR/progress/scout_$1.md" ] && n=2;;
    documenter) n=1; _batch_rec; [ -n "$BREC_ID" ] && [ -f "$HARNESS_DIR/progress/documenter_$BREC_ID.md" ] && n=2;;
    *)
      _eff_risk "$1"; risk="$REPLY"; _score_of "$1"
      n=$RG_WORK; [ "$risk" = high ] && n=$RG_STRONG
      n=$(( n + SC_STEPS ))   # the implementer's rung; the checkers follow it
      case "$2" in
        implementer) ;;
        security-reviewer|db-reviewer) [ "$n" -lt "$RG_STRONG" ] && n=$RG_STRONG;;
        *) [ "$n" -lt "$RG_CHECK" ] && n=$RG_CHECK
           [ "$risk" != high ] && [ "$n" -gt "$RG_STRONG" ] && n=$RG_STRONG;;
      esac
      case "$2" in implementer|reviewer) ;; *) m="$(model_rung "$(role_field "$2" model)")"; [ "$m" -gt "$n" ] && n="$m";; esac;;
  esac
  [ "$n" -gt "$top" ] && n="$top"; [ "$n" -lt 1 ] && n=1
  REPLY="$n"
}
rung_for() { _rung "$1" "$2"; echo "$REPLY"; }
# model_line <id> <role> -> "model=<m> effort=<e> rung=<n>/<N> (<why>)"
model_line() {
  local n top rk why
  if [ "$2" = "arbiter" ]; then
    n="$(arbiter_effort)"; _score_of "$1"
    [ -z "${ARBITER_EFFORT:-}" ] && [ "$n" = high ] && [ "$SC_STEPS" -gt 0 ] && n=xhigh   # the first try was not enough
    echo "model=${ARBITER_MODEL:-inherit} effort=${n:-default} (ARBITER_MODEL and ARBITER_EFFORT in harness/config.sh)"; return
  fi
  _rung "$1" "$2"; n="$REPLY"; _ladder "$n"; top="$REPLY"
  case "$2" in
    scout) why="first scout run"; [ "$n" -ge 2 ] && why="a second scout run uses the next rung";;
    documenter) why="documentation pass"; [ "$n" -ge 2 ] && why="a second documentation pass uses the next rung";;
    *) _eff_risk "$1"; rk="$REPLY"; _score_of "$1"; why="risk $rk, step-ups $SC_STEPS";;
  esac
  echo "model=$LAD_MODEL effort=${LAD_EFFORT:-default} rung=$n/$top ($why)"
}

# branch_files <id> -> files the feature's branch changed since it left its start branch, with the
# worktree's uncommitted and untracked files (harness state excluded).
branch_files() {
  local b="harness/$1" sb="" base w x
  git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$b" || return 0
  [ -f "$HARNESS_DIR/progress/start_$1" ] && IFS=' ' read -r x x x sb x < "$HARNESS_DIR/progress/start_$1"
  sb="${sb%"$CR"}"; [ -n "$sb" ] || sb="$(main_branch)"
  base="$(git -C "$PROJECT_DIR" merge-base "$b" "$sb" 2>/dev/null)" || return 0
  {
    git -C "$PROJECT_DIR" -c core.quotePath=false diff --name-only --no-renames "$base" "$b" 2>/dev/null   # a rename lists both paths
    w="$PROJECT_DIR/.worktrees/$1"
    if [ -e "$w/.git" ]; then
      git -C "$w" -c core.quotePath=false diff --name-only --no-renames HEAD 2>/dev/null
      git -C "$w" -c core.quotePath=false ls-files --others --exclude-standard 2>/dev/null
    fi
  } | grep -v -e '^harness/features.json$' -e '^harness/progress/' -e '^harness/memory/' -e '^harness/docs/requirements.md$' | LC_ALL=C sort -u
}
# changed_files <id> -> the project files the feature changed: its branch, or without one everything that
# differs from its checkpoint (committed or not). Under harness/ only harness/docs/ counts.
changed_files() {
  local cp
  if git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/harness/$1" 2>/dev/null; then branch_files "$1"
  else
    git_ok || return 0
    cp="$(checkpoint_of "$1" 2>/dev/null)"; [ -n "$cp" ] && git -C "$PROJECT_DIR" cat-file -e "$cp^{commit}" 2>/dev/null || return 0
    git -C "$PROJECT_DIR" -c core.quotePath=false diff --name-only --no-renames "$cp" 2>/dev/null
    git -C "$PROJECT_DIR" -c core.quotePath=false ls-files --others --exclude-standard 2>/dev/null
  fi | awk '$0 == "harness/docs/requirements.md" { next } /^harness\// && !/^harness\/docs\// { next } { print }' | LC_ALL=C sort -u
}
# path_roles <id> -> the added roles whose "paths:" patterns match a file the feature changed.
path_roles() {
  local r ps p f files="" got=""
  for r in $(added_roles); do
    ps="$(role_field "$r" paths)"; ps="${ps//[\"\']/}"; _words "$ps"; ps="$REPLY"
    [ -n "$ps" ] || continue
    [ -n "$got" ] || { files="$(changed_files "$1")"; got=1; }
    [ -n "$files" ] || return 0
    while [ -n "$ps" ]; do
      p="${ps%%"$NL"*}"; ps="${ps#*"$NL"}"
      while IFS= read -r f; do covers "$p" "$f" && { echo "$r"; break 2; }; done <<< "$files"
    done
  done
  return 0
}
