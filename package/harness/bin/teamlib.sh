#!/usr/bin/env bash
# harness/bin/teamlib.sh — team mode helpers: paths, scout reports, the batch plan,
# claims, risk and model rungs. Sourced after lib.sh; not run directly.
# Speed: Git Bash on Windows pays tens of milliseconds for every process it starts, so these
# helpers parse in bash itself. A name starting with _ returns its result in REPLY (no subshell);
# the plain names print it, for scripts and tests.

BATCH="$HARNESS_DIR/progress/batch.md"          # the batch plan: batch.sh plan writes it, the leader edits it
BATCHREC="$HARNESS_DIR/progress/.batch"          # the checked batch: <id> <plan cksum> <base sha> <epoch> <ids at first check>
BATCHDONE="$HARNESS_DIR/progress/.batch_done"    # written each time a task of a batch is done: the commit its tests ran on ("" = not known)
DOCSDUE="$HARNESS_DIR/progress/docs_due.tsv"    # closed batches whose documentation pass is still due: <batch> TAB <base sha> TAB <id,id,...>
COMBINED_ROLES=" security-reviewer test-reviewer "   # added roles whose one report may cover several tasks of the open batch
team_on() { [ "${PARALLEL:-1}" -gt 1 ]; }
# The lean settings: only the exact new value turns one on; any other value keeps the stricter old way.
sec_lean()    { [ "${SECURITY_REVIEW_MODE:-}" = "high_risk_or_pr" ]; }
review_lean() { [ "${REVIEW_GRANULARITY:-}" = "risk_based" ]; }
docs_per_pr() { [ "${DOC_PASS_MODE:-}" = "per_pr" ]; }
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
  local a; _cb "$1"; a="$REPLY"; _cb "$2"; _base_overlaps "$a" "$REPLY"
}
_base_overlaps() { # <a> <b> — the same for two fixed folders or files ("" = anywhere); wildcards mean nothing here
  local a="$1" b="$2"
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
# _scout_file <id> -> REPLY: the scout's report; with none, 1.8.1: the feature's spec (harness/docs/specs/<id>.md)
# when it is pre-scoped, that is it has a Touches list and a Questions line. Returns 1 when neither is there.
_scout_file() {
  local s="$HARNESS_DIR/docs/specs/$1.md"
  REPLY="$HARNESS_DIR/progress/scout_$1.md"; [ -f "$REPLY" ] && return 0
  [ -f "$s" ] || return 1
  _md_get "$s" "" Touches list; [ -n "$REPLY" ] || { REPLY="$HARNESS_DIR/progress/scout_$1.md"; return 1; }
  grep -q '^[*_ -]*Questions:' "$s" 2>/dev/null || { REPLY="$HARNESS_DIR/progress/scout_$1.md"; return 1; }
  REPLY="$s"
}
_scout() { _scout_file "$1"; _md_get "$REPLY" "" "$2" "$3"; }
scout_field() { _scout "$1" "$2" field; [ -n "$REPLY" ] && printf '%s\n' "$REPLY"; return 0; }
scout_list() { _scout "$1" "$2" list; printf '%s' "$REPLY"; }
# _reuse_lines <id> -> REPLY: the scout's "Reuse:" line and its items as written (1.9.0: what the task calls or
# parameterizes instead of writing it again); "" for a report without the line. For the brief only: no fence, no risk.
_reuse_lines() {
  local line s on="" out=""
  _scout_file "$1" || { REPLY=""; return 0; }
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%"$CR"}"; s="${line#"${line%%[!*_ -]*}"}"
    if [ -z "$on" ]; then
      case "$s" in "Reuse:"*) on=1; s="${s#Reuse:}"; out="Reuse:${s#"${s%%[!*_]*}"}$NL";; esac
      continue
    fi
    case "$line" in *[![:space:]]*) ;; *) continue;; esac
    s="${line#"${line%%[![:space:]]*}"}"
    case "$s" in [-*][[:space:]]*) s="${s#?}"; s="${s#"${s%%[![:space:]]*}"}"; _is_key "$s" && break; out="$out- $s$NL";; *) break;; esac
  done < "$REPLY"
  REPLY="$out"
}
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
  _scout_file "$id"; sf="$REPLY"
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
# _changed_raw <id> -> REPLY: changed_raw, one file per line, asked from git once per process.
_changed_raw() {
  local v=""
  if _safe_id "$1"; then eval "v=\${_cf_$1+set}"; [ "$v" = set ] && { eval "REPLY=\$_cf_$1"; return 0; }; fi
  REPLY="$(changed_raw "$1")"
  _safe_id "$1" && eval "_cf_$1=\$REPLY"
  return 0
}
_changed() { # <id> -> REPLY: the same list as changed_files, from _changed_raw
  local f out=""
  _changed_raw "$1"
  while IFS= read -r f; do case "$f" in harness/docs/*) ;; ""|harness/*) continue;; esac; out="$out$f$NL"; done <<< "$REPLY"
  REPLY="${out%"$NL"}"
}
# _changed_high <id> — a file the feature really changed is a HIGH_RISK path: matched like _reaches_high, but each
# name is taken literally (a [ in app/[id]/page.ts is no wildcard).
_changed_high() {
  local hs h f files v rc=1
  [ -n "$HIGH_RISK" ] || return 1
  if _safe_id "$1"; then eval "v=\${_ch_$1-}"; [ -n "$v" ] && return "$v"; fi
  _changed "$1"; files="$REPLY"; _words "$HIGH_RISK"; hs="$REPLY"
  while [ -n "$files" ] && [ -n "$hs" ] && [ $rc -ne 0 ]; do
    h="${hs%%"$NL"*}"; hs="${hs#*"$NL"}"; _cb "$h"
    if [ -n "$REPLY" ]; then while IFS= read -r f; do _base_overlaps "$REPLY" "$f" && { rc=0; break; }; done <<< "$files"
    else
      shopt -s nocasematch
      while IFS= read -r f; do covers "$h" "$f" && { rc=0; break; }; done <<< "$files"
      shopt -u nocasematch
    fi
  done
  _safe_id "$1" && eval "_ch_$1=$rc"
  return $rc
}
# _review_risk <id> -> REPLY low|medium|high: _eff_risk, raised to high by the files really changed. It decides
# who reviews. The git part is remembered per process: call it before any $(...), not inside one.
_review_risk() {
  local r; _eff_risk "$1"; r="$REPLY"
  [ "$r" != high ] && _changed_high "$1" && r=high
  REPLY="$r"
}
review_risk() { _review_risk "$1"; echo "$REPLY"; }
# light_change <id> — only documents and styles changed: no instruction file for an AI, and nothing of the harness
# itself (its scripts, hooks, roles, skills, settings), which changed_files leaves out.
light_change() {
  local f files v rc=0
  if _safe_id "$1"; then eval "v=\${_lc_$1-}"; [ -n "$v" ] && return "$v"; fi
  _changed_raw "$1"; files="$REPLY"; [ -n "$files" ] || rc=1
  shopt -s nocasematch
  [ $rc -eq 0 ] && while IFS= read -r f; do
    case "/$f" in */AGENTS.md|*/CLAUDE.md|*/CLAUDE.local.md|*/.claude/*) rc=1; break;; esac
    case "$f" in harness/docs/*) ;; harness/*) rc=1; break;; esac
    case "$f" in *.md|*.rst|*.adoc|*.css|*.scss|*.sass|*.less) ;; *) rc=1; break;; esac
  done <<< "$files"
  shopt -u nocasematch
  _safe_id "$1" && eval "_lc_$1=$rc"
  return $rc
}

# ---- combined reviews: one pass over all low and medium risk tasks of the open batch ----
_combined_report() { _batch_rec; REPLY="${BREC_ID:+$HARNESS_DIR/progress/$1_$BREC_ID.md}"; }   # <role> -> REPLY: its path ("" = no open batch)
combined_report() { _combined_report "$1"; [ -n "$REPLY" ] && echo "$REPLY"; return 0; }
# _combined_covers <id> <role> — the open batch's combined report exists and may count for this task. Its
# freshness and its verdict are for the caller.
_combined_covers() {
  sec_lean && team_on || return 1
  case "$COMBINED_ROLES" in *" $2 "*) ;; *) return 1;; esac
  _combined_report "$2"; [ -n "$REPLY" ] && [ -f "$REPLY" ] || return 1
  _md_get "$REPLY" "" Covers field; _strip_notes "${REPLY//"$_BT"/}"; _words "$REPLY"
  case "$NL$REPLY" in *"$NL$1$NL"*) ;; *) return 1;; esac
  batch_lists "$1" || return 1
  _review_risk "$1"; [ "$REPLY" != high ]
}
# _combinable -> REPLY: the open batch's tasks in progress, not parked and not high risk, in plan order.
_combinable() {
  local line s k='{"id": "' run=" " ids i out=""
  REPLY=""; team_on || return 0
  _batch_rec; [ -n "$BREC_ID" ] && [ -f "$FEATURES" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in *'{"id": "F'*'", "status": "in_progress", '*) s="${line#*"$k"}"; run="$run${s%%\"*} ";; esac
  done < "$FEATURES"
  _batch_tasks; ids="$REPLY"
  for i in $ids; do
    case "$run" in *" $i "*) ;; *) continue;; esac
    is_parked "$i" && continue
    _review_risk "$i"; [ "$REPLY" = high ] || out="$out $i"
  done
  REPLY="${out# }"
}
# _docs_due_ids -> REPLY: the batches in docs_due.tsv, oldest first; _docs_due_last -> REPLY: the last one.
_docs_due_ids() {
  local b x out=""
  [ -f "$DOCSDUE" ] && while IFS=$'\t' read -r b x || [ -n "$b" ]; do b="${b%"$CR"}"; [ -n "$b" ] && out="$out $b"; done < "$DOCSDUE"
  REPLY="${out# }"
}
_docs_due_last() { _docs_due_ids; REPLY="${REPLY##* }"; }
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
_start_rungs() { # RG_LOW: START_RUNGS low (unset: RG_WORK); RG_WORK: the first rung that is not haiku (none: 1); RG_STRONG: the first that is not haiku,
  # sonnet or inherit (none: the top); RG_CHECK: one above RG_WORK, at most RG_STRONG
  local r i=0; RG_WORK=0; RG_STRONG=0
  for r in $MODEL_LADDER; do
    i=$(( i + 1 )); r="${r%%:*}"
    case "$r" in *haiku*) continue;; esac; [ "$RG_WORK" -eq 0 ] && RG_WORK=$i
    case "$r" in *sonnet*|inherit) continue;; esac; [ "$RG_STRONG" -eq 0 ] && RG_STRONG=$i
  done
  [ "$RG_WORK" -eq 0 ] && RG_WORK=1; [ "$RG_STRONG" -eq 0 ] && RG_STRONG=$i
  RG_LOW=$RG_WORK
  # 1.8.1: START_RUNGS="low=1 medium=2 high=4" names the starting rungs by position, whatever the models
  # are called. Unset (an older config.sh): the name rule above, and low risk starts with medium.
  local w k v sr="${START_RUNGS:-}"
  # A ladder with no haiku, sonnet or inherit rung gives the name rule nothing to go by: use positions.
  [ -z "$sr" ] && case " $MODEL_LADDER " in *haiku*|*sonnet*|*inherit*) ;; *) sr="medium=2 high=4";; esac
  if [ -n "$sr" ]; then
    for w in $sr; do
      k="${w%%=*}"; v="${w#*=}"; case "$v" in ''|*[!0-9]*) continue;; esac
      [ "$v" -lt 1 ] && v=1; [ "$v" -gt "$i" ] && v=$i
      case "$k" in low) RG_LOW=$v;; medium) RG_WORK=$v;; high) RG_STRONG=$v;; esac
    done
    [ "$RG_WORK" -lt "$RG_LOW" ] && RG_WORK=$RG_LOW; [ "$RG_STRONG" -lt "$RG_WORK" ] && RG_STRONG=$RG_WORK
  fi
  RG_CHECK=$(( RG_WORK + 1 )); [ "$RG_CHECK" -gt "$RG_STRONG" ] && RG_CHECK=$RG_STRONG; [ "$RG_CHECK" -lt "$RG_WORK" ] && RG_CHECK=$RG_WORK
  return 0
}
# _rung <id> <role> -> REPLY: the rung its helper runs on.
_rung() {
  local n m top risk
  _ladder; top="$REPLY"; _start_rungs
  case "$2" in
    scout) n=1; [ -f "$HARNESS_DIR/progress/scout_$1.md" ] && n=2;;
    documenter) n=1; _batch_rec; m="$BREC_ID"; [ -n "$m" ] || { _docs_due_last; m="$REPLY"; }
       [ -n "$m" ] && [ -f "$HARNESS_DIR/progress/documenter_$m.md" ] && n=2;;
    *)
      _eff_risk "$1"; risk="$REPLY"; _score_of "$1"
      n=$RG_WORK; [ "$risk" = high ] && n=$RG_STRONG; [ "$risk" = low ] && n=$RG_LOW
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
changed_files() { changed_raw "$1" | awk '/^harness\// && !/^harness\/docs\// { next } { print }'; }
changed_raw() { # <id> -> the same with the rest of harness/; only the harness state (STATE_PATHS) is left out
  local cp
  if git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/harness/$1" 2>/dev/null; then branch_files "$1"
  else
    git_ok || return 0
    cp="$(checkpoint_of "$1" 2>/dev/null)"; [ -n "$cp" ] && git -C "$PROJECT_DIR" cat-file -e "$cp^{commit}" 2>/dev/null || return 0
    git -C "$PROJECT_DIR" -c core.quotePath=false diff --name-only --no-renames "$cp" 2>/dev/null
    git -C "$PROJECT_DIR" -c core.quotePath=false ls-files --others --exclude-standard 2>/dev/null
  fi | awk -v s="$STATE_PATHS" 'BEGIN { n = split(s, p, " ") } { for (i = 1; i <= n; i++) if ($0 == p[i] || index($0, p[i] "/") == 1) next; print }' | LC_ALL=C sort -u
}
# path_roles <id> -> the added roles whose "paths:" patterns match a file the feature changed.
path_roles() {
  local r ps p f files="" got=""
  for r in $(added_roles); do
    ps="$(role_field "$r" paths)"; ps="${ps//[\"\']/}"; _words "$ps"; ps="$REPLY"
    [ -n "$ps" ] || continue
    [ -n "$got" ] || { _changed "$1"; files="$REPLY"; got=1; }
    [ -n "$files" ] || return 0
    while [ -n "$ps" ]; do
      p="${ps%%"$NL"*}"; ps="${ps#*"$NL"}"
      while IFS= read -r f; do covers "$p" "$f" && { echo "$r"; break 2; }; done <<< "$files"
    done
  done
  return 0
}

# ---- final check (REVIEW_GRANULARITY="final_check" in team mode): merged tasks wait on an integration
# branch (.worktrees/_pr) until one reviewer has compared every acceptance criterion with the code ----
INTFILE="$HARNESS_DIR/progress/integration.tsv"   # branch TAB base sha TAB user branch TAB created (ISO)
FINAL="$HARNESS_DIR/progress/final_check.md"       # the reviewer's report: "| F001.1 | SHIPPED | evidence |" rows
FINDINGS="$HARNESS_DIR/progress/findings.tsv"      # n TAB criterion TAB date TAB base sha TAB open|fixed <sha> TAB text
ACCEPTED="$HARNESS_DIR/progress/accepted.tsv"      # criterion TAB date TAB reason: differences the user accepted
final_mode() { [ "${REVIEW_GRANULARITY:-}" = "final_check" ] && team_on; }
int_dir() { echo "$PROJECT_DIR/.worktrees/_pr"; }
_int_rec() { # sets INT_BRANCH INT_BASE INT_USER INT_AT from progress/integration.tsv ("" when none)
  INT_BRANCH="" INT_BASE="" INT_USER="" INT_AT=""
  [ -f "$INTFILE" ] && IFS=$'\t' read -r INT_BRANCH INT_BASE INT_USER INT_AT < "$INTFILE"
  INT_AT="${INT_AT%"$CR"}"; return 0
}
int_branch() { _int_rec; [ -n "$INT_BRANCH" ] && echo "$INT_BRANCH"; return 0; }
int_open() { [ -f "$INTFILE" ] && [ -e "$PROJECT_DIR/.worktrees/_pr/.git" ]; }
# start_ref — the branch new feature worktrees start from (and merge into): the integration branch while open.
start_ref() { if int_open; then int_branch; else main_branch; fi; }
# int_create <batch id> — branch harness/pr-<batch id> from the user's branch HEAD, in its own worktree
# .worktrees/_pr (git-ignored like the feature worktrees); records it in progress/integration.tsv.
int_create() {
  local id="$1" b ub sha ex d="$PROJECT_DIR/.worktrees/_pr"
  case "$id" in ""|*[!A-Za-z0-9_-]*) echo "int_create: '$id' is not a batch id" >&2; return 1;; esac
  git_ok || { echo "the final check needs a git repository" >&2; return 1; }
  [ -f "$INTFILE" ] && { echo "an integration branch is already recorded ($(int_branch)) in harness/progress/integration.tsv" >&2; return 1; }
  ub="$(main_branch)"; [ -n "$ub" ] || { echo "the main folder is not on a branch (detached HEAD): the integration branch needs one to start from" >&2; return 1; }
  sha="$(git_head)"; [ -n "$sha" ] || { echo "the integration branch needs at least one commit" >&2; return 1; }
  b="harness/pr-$id"
  git -C "$PROJECT_DIR" worktree prune 2>/dev/null
  git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$b" && { echo "branch $b already exists. Ask the user whether to delete it or rename it." >&2; return 1; }
  [ -e "$d" ] && { echo "$d already exists: remove it first (git worktree remove \"$d\"), the user decides" >&2; return 1; }
  ex="$(git -C "$PROJECT_DIR" rev-parse --git-path info/exclude)"; case "$ex" in /*|[A-Za-z]:*) ;; *) ex="$PROJECT_DIR/$ex";; esac
  mkdir -p "$(dirname "$ex")"; grep -qxF '/.worktrees/' "$ex" 2>/dev/null || echo '/.worktrees/' >> "$ex"
  git -C "$PROJECT_DIR" worktree add -q -b "$b" "$d" "$sha" || { echo "git worktree add failed; no integration branch was made." >&2; return 1; }
  mkdir -p "$HARNESS_DIR/progress"
  rm -f "$INTOWN" "$INTTESTED"   # nothing proved on an earlier integration branch counts here
  put_text "$INTFILE" "$b"$'\t'"$sha"$'\t'"$ub"$'\t'"$(now)"
  log_event int_create "$b $sha $ub"
  echo "Integration branch $b made from $ub at $(printf '%s' "$sha" | cut -c1-8), in $d. Finished tasks merge there until the final check passes."
}
# _int_users -> REPLY: the features whose work must still merge into the open integration branch: started from it
# and neither done nor rolled back (parked ones too, in a batch or not), or in progress in a worktree without a
# start record, so nobody can tell. Deleting the branch under them leaves work that can never be finished.
_int_users() {
  local f id x sb out="" have=" "
  _int_rec; REPLY=""; [ -n "$INT_BRANCH" ] || return 0
  for f in "$HARNESS_DIR"/progress/start_*; do
    case "$f" in *.tmp.*) continue;; esac   # a write that never ended (put_text)
    [ -f "$f" ] || continue
    id="${f##*/start_}"; have="$have$id "; sb=""
    IFS=' ' read -r x x x sb x < "$f"; sb="${sb%"$CR"}"
    [ "$sb" != "$INT_BRANCH" ] || out="$out $id"
  done
  for f in "$PROJECT_DIR"/.worktrees/*/; do
    f="${f%/}"; id="${f##*/}"; [ -e "$f/.git" ] && [ "$id" != _pr ] || continue
    case "$have" in *" $id "*) continue;; esac
    x="$(feature_by_id "$id")"; [ -n "$x" ] && [ "$(feature_state "$x")" = in_progress ] && out="$out $id"
  done
  REPLY="${out# }"; return 0
}
INT_USERS_HOW="finish each one (bash harness/bin/feature.sh start <id> resumes a parked one), or set its work aside on a branch of its own:"
# int_remove — remove the integration worktree, delete its branch (git branch -d: only when merged) and the record.
# 1 when a feature still needs the branch, or the worktree cannot be removed (untracked or changed files): nothing
# else is changed then.
int_remove() {
  local d="$PROJECT_DIR/.worktrees/_pr" b
  _int_users; [ -z "$REPLY" ] || { echo "$INT_BRANCH is kept: $REPLY started from it and must still merge there" >&2; return 1; }
  _int_rec; b="$INT_BRANCH"
  if [ -e "$d/.git" ]; then
    git -C "$PROJECT_DIR" worktree remove "$d" 2>/dev/null || { echo "could not remove $d (changed, untracked or open files there)" >&2; return 1; }
  fi
  git -C "$PROJECT_DIR" worktree prune 2>/dev/null
  if [ -n "$b" ] && git -C "$PROJECT_DIR" show-ref --verify -q "refs/heads/$b"; then
    git -C "$PROJECT_DIR" branch -q -d "$b" 2>/dev/null || echo "branch $b was kept: it has commits $(main_branch) does not have (git branch -d refused)" >&2
  fi
  rm -f "$INTFILE" "$HARNESS_DIR/progress/int_done" "$INTOWN" "$INTTESTED"
  log_event int_remove "$b"
  return 0
}
# ---- 1.6.0: what feature.sh done proved on the integration branch, so close --pr does not prove it twice ----
INTOWN="$HARNESS_DIR/progress/int_own"         # id TAB HEAD before TAB HEAD after: merged after a review of its own
INTTESTED="$HARNESS_DIR/progress/int_tested"   # sha TAB test sum: the integration HEAD feature.sh done ran TEST_COMMAND on
# test_sum -> REPLY: a checksum of TEST_COMMAND, so a changed command is never taken as tested.
test_sum() { REPLY="$(printf '%s' "${TEST_COMMAND:-}" | cksum | cut -d ' ' -f 1)"; }
_first_field() { REPLY=""; [ -f "$1" ] && IFS=$'\t' read -r REPLY _ < "$1"; REPLY="${REPLY%"$CR"}"; return 0; }
# int_tested_at <sha> — feature.sh done ran the current TEST_COMMAND, and it passed, on exactly this commit.
int_tested_at() {
  local s t
  [ -n "$1" ] && [ -f "$INTTESTED" ] && [ -n "${TEST_COMMAND:-}" ] && [ "${KNOWN_RED:-}" != "yes" ] || return 1
  IFS=$'\t' read -r s t < "$INTTESTED"; t="${t%"$CR"}"
  test_sum; [ "$s" = "$1" ] && [ "$t" = "$REPLY" ]
}
# int_own_has <id> — feature.sh done recorded the task as reviewed on its own (int_own).
int_own_has() { [ -f "$INTOWN" ] && tr -d '\r' < "$INTOWN" | cut -f 1 | grep -qxF "$1"; }
# int_own_only <ids> — no combined final check is needed: every task was reviewed on its own (high risk), no
# finding was ever recorded, and every commit on the integration branch came in through those merges: they
# chain from the branch's base to its HEAD, each starting where the one before ended. A batch.sh sync, a fix
# or a commit made by hand breaks the chain (also when another done follows it): the final check, as in 1.5.0.
# Anything not recorded counts as not reviewed: then the final check is required, as in 1.5.0.
int_own_only() {
  local i h
  [ -n "$*" ] || return 1
  local cur id pre post
  for i in "$@"; do int_own_has "$i" || return 1; done
  [ -s "$FINDINGS" ] && return 1
  h="$(git -C "$PROJECT_DIR/.worktrees/_pr" rev-parse --verify -q HEAD 2>/dev/null)"; [ -n "$h" ] || return 1
  _first_field "$INTTESTED"; [ "$REPLY" = "$h" ] || return 1
  _int_rec; cur="$INT_BASE"; [ -n "$cur" ] || return 1
  while IFS=$'\t' read -r id pre post || [ -n "$id" ]; do
    post="${post%"$CR"}"; [ -n "$id" ] || continue
    [ -n "$pre" ] && [ "$pre" = "$cur" ] && [ -n "$post" ] || return 1
    cur="$post"
  done < "$INTOWN"
  [ "$cur" = "$h" ]
}
# _int_tasks -> REPLY: the features whose work is on the integration branch: those of the closed batches in
# progress/docs_due.tsv and the done tasks of the open batch, in that order, each once.
_int_tasks() {
  local b x ids i line s k='{"id": "' dn=" " out=" "
  [ -f "$DOCSDUE" ] && while IFS=$'\t' read -r b x ids || [ -n "$b" ]; do
    ids="${ids%"$CR"}"; for i in ${ids//,/ }; do case "$out" in *" $i "*) ;; *) out="$out$i ";; esac; done
  done < "$DOCSDUE"
  _batch_rec
  if [ -n "$BREC_ID" ] && [ -f "$FEATURES" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in *'{"id": "F'*'", "status": "done", '*) s="${line#*"$k"}"; dn="$dn${s%%\"*} ";; esac
    done < "$FEATURES"
    _batch_tasks
    for i in $REPLY; do case "$dn" in *" $i "*) case "$out" in *" $i "*) ;; *) out="$out$i ";; esac;; esac; done
  fi
  # Features merged into the integration branch outside a batch (feature.sh done writes progress/int_done).
  [ -f "$HARNESS_DIR/progress/int_done" ] && while IFS= read -r i || [ -n "$i" ]; do
    i="${i%"$CR"}"; case "$i" in F[0-9]*) case "$out" in *" $i "*) ;; *) out="$out$i ";; esac;; esac
  done < "$HARNESS_DIR/progress/int_done"
  out="${out# }"; REPLY="${out% }"
}
int_tasks() { local i; _int_tasks; for i in $REPLY; do echo "$i"; done; }
# criteria_lines <feature id> -> "F001.1<TAB>text" per acceptance criterion of features.json (unescaped as
# feature_criteria in feature.sh does: \x -> x).
criteria_lines() {
  local l; l="$(feature_by_id "$1")"; [ -n "$l" ] || return 0
  printf '%s\n' "$l" | awk -v id="$1" '{
    i = index($0, "\"criteria\": ["); if (!i) exit
    s = substr($0, i + 13); n = 0; ins = 0; t = ""
    for (j = 1; j <= length(s); j++) {
      c = substr(s, j, 1)
      if (ins) {
        if (c == "\\") { j++; t = t substr(s, j, 1) }
        else if (c == "\"") { ins = 0; n++; printf "%s.%d\t%s\n", id, n, t; t = "" }
        else t = t c
      } else if (c == "\"") ins = 1
      else if (c == "]") exit
    }
  }'
}
_cell() { # <table cell> -> REPLY: trimmed, without ** _ and backticks
  local c="${1//[*_]/}"; c="${c//"$_BT"/}"
  c="${c#"${c%%[![:space:]]*}"}"; REPLY="${c%"${c##*[![:space:]]}"}"
}
# _final_row <criterion> -> REPLY: its status in final_check.md, SHIPPED, MISSING or DIFFERENT (any case in the
# report), another word as written, "?" for an empty status, "" for no row; FINAL_EVIDENCE: the rest of the row.
# The last row for a criterion counts (a re-check may add one).
_final_row() {
  local line s c st ev
  REPLY=""; FINAL_EVIDENCE=""
  [ -f "$FINAL" ] || return 0
  st=""; ev=""
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%"$CR"}"; s="${line#"${line%%[![:space:]]*}"}"
    case "$s" in "|"*"|"*) s="${s#|}";; *) continue;; esac
    _cell "${s%%|*}"; [ "$REPLY" = "$1" ] || continue
    s="${s#*|}"; c="${s%%|*}"; [ "$c" = "$s" ] && s="" || s="${s#*|}"
    s="${s%"${s##*[!|[:space:]]}"}"
    _cell "$c"; st="$REPLY"; [ -n "$st" ] || st="?"
    shopt -s nocasematch
    case "$st" in shipped) st=SHIPPED;; missing) st=MISSING;; different) st=DIFFERENT;; esac
    shopt -u nocasematch
    s="${s#"${s%%[![:space:]]*}"}"; ev="$s"
  done < "$FINAL"
  REPLY="$st"; FINAL_EVIDENCE="$ev"
}
# _has_evidence <text> — a path:line, or the word "test" (any case) followed by a name.
_has_evidence() {
  local re1='[A-Za-z0-9_./-]+:[0-9]+' re2='(^|[^A-Za-z])[Tt][Ee][Ss][Tt][A-Za-z0-9_./-]*[[:space:]:]+[^[:space:]]'
  [[ $1 =~ $re1 ]] || [[ $1 =~ $re2 ]]
}
# accepted <criterion> — the user accepted its difference (batch.sh accept): listed in progress/accepted.tsv.
accepted() {
  local c x
  [ -f "$ACCEPTED" ] || return 1
  while IFS=$'\t' read -r c x || [ -n "$c" ]; do [ "${c%"$CR"}" = "$1" ] && return 0; done < "$ACCEPTED"
  return 1
}
# _open_findings -> REPLY: the number of findings still open in progress/findings.tsv.
_open_findings() {
  local n x c d b s t k=0
  [ -f "$FINDINGS" ] && while IFS=$'\t' read -r n c d b s t || [ -n "$n" ]; do [ "${s%"$CR"}" = open ] && k=$(( k + 1 )); done < "$FINDINGS"
  REPLY="$k"
}
# final_problems <criterion...> — one line per reason the final check does not pass yet; silent when it passes.
final_problems() {
  local c ct mt v bad=""
  [ -f "$FINAL" ] || { echo "no final check report: harness/progress/final_check.md (bash harness/bin/batch.sh final prints what the reviewer checks)"; return 0; }
  if int_open; then
    ct="$(git -C "$PROJECT_DIR/.worktrees/_pr" log -1 --format=%ct 2>/dev/null)"; mt="$(file_epoch "$FINAL")"
    case "$ct$mt" in *[!0-9]*|"") ;; *) [ -n "$ct" ] && [ -n "$mt" ] && [ "$mt" -lt "$ct" ] && echo "harness/progress/final_check.md is older than the last commit on $(int_branch): the reviewer checks again (bash harness/bin/batch.sh final)";; esac
  fi
  for c in "$@"; do
    _final_row "$c"
    case "$REPLY" in
      "") echo "$c: no row in harness/progress/final_check.md";;
      SHIPPED) _has_evidence "$FINAL_EVIDENCE" || echo "$c: SHIPPED without evidence (a path:line or a test name)";;
      MISSING|DIFFERENT)
        if ! accepted "$c"; then
          bad=1
          echo "$c is $REPLY and not accepted: fix it (bash harness/bin/batch.sh fix $c \"finding\"), or the user accepts the difference (bash harness/bin/batch.sh accept $c \"reason\")"
          [ "$REPLY" = DIFFERENT ] && ! _has_evidence "$FINAL_EVIDENCE" && echo "$c: DIFFERENT without evidence (a path:line or a test name)"
        fi;;
      *) bad=1; echo "$c: unknown status '$REPLY' (SHIPPED, MISSING or DIFFERENT)";;
    esac
  done
  if [ -n "$bad" ]; then
    v="$(report_verdict "$FINAL")"
    [ "$v" = PASS ] || echo "final_check.md: the verdict is ${v:-missing}, and a criterion is neither SHIPPED nor accepted"
  fi
  return 0
}

# ---- learning: lessons with a root cause (learn.sh --cause <tag> [--paths "..."]) shown to the next builder ----
# lessons_for <id> -> up to 5 lines "- L0012 (cause): text": lessons with a cause tag (not "general") whose
# [paths: ...] reach the task's claims (its fence, else its scout's Touches, else the files it changed) first,
# then those whose cause words (3 letters or more) appear in the feature's title.
lessons_for() {
  local id="$1" cl="" title tl l r lid tag text ps p x w ws hit first="" second="" n=0
  _claims "$id" plan; cl="$REPLY"
  case "$cl" in *"p:"*) ;; *) _claims "$id" scout; cl="$REPLY";; esac
  case "$cl" in *"p:"*) ;; *) cl=""; [ -f "$HARNESS_DIR/progress/start_$id" ] && _changed "$id" && while IFS= read -r x; do [ -n "$x" ] && cl="${cl}p:$x$NL"; done <<< "$REPLY";; esac
  title="$(feature_title "$(feature_by_id "$id")")"
  tl=" $(printf '%s' "$title" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9' ' ') "
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    r="${l#- }"; lid="${r%% | *}"; r="${r#* | }"; r="${r#* | }"; r="${r#* | }"
    tag="${r%% | *}"; text="${r#* | }"; [ "$tag" != "$r" ] || continue
    _cell "$tag"; tag="$REPLY"
    case "$tag" in ""|general|-) continue;; esac
    hit=""
    case "$text" in *"[paths: "*"]"*)
      ps="${text##*\[paths: }"; ps="${ps%%]*}"; _words "$ps"; ps="$REPLY"
      while [ -n "$ps" ] && [ -z "$hit" ]; do
        p="${ps%%"$NL"*}"; ps="${ps#*"$NL"}"; _np "$p"; p="$REPLY"; [ -n "$p" ] || continue
        x="$cl"
        while [ -n "$x" ]; do w="${x%%"$NL"*}"; x="${x#*"$NL"}"; case "$w" in p:*) overlaps "$p" "${w#p:}" && { hit=1; break; };; esac; done
      done;;
    esac
    if [ -n "$hit" ]; then first="$first- $lid ($tag): $text$NL"; continue; fi
    ws="${tag//-/ }"
    for w in $ws; do
      [ "${#w}" -ge 3 ] || continue
      case "$tl" in *" $w "*) second="$second- $lid ($tag): $text$NL"; break;; esac
    done
  done <<< "$(lesson_lines "$LESSONS"; lesson_lines "$GLOBAL")"
  x="$first$second"
  while [ -n "$x" ] && [ "$n" -lt 5 ]; do printf '%s\n' "${x%%"$NL"*}"; x="${x#*"$NL"}"; n=$(( n + 1 )); done
  return 0
}

# ---- 1.8.1: settings that save AI tokens and test time, printed as one-line tips (never a warning) ----
token_tips() {
  local f s=""
  [ -n "$TEST_COMMAND" ] || return 0
  [ -n "$PRE_REVIEW_COMMAND" ] || echo "TIP      set PRE_REVIEW_COMMAND in harness/config.sh (e.g. \"npm run lint && npx tsc --noEmit\"): feature.sh ready runs it before any reviewer wakes, at 0 AI tokens, so no review round is spent on what a linter finds"
  [ -n "${START_RUNGS:-}" ] || echo "TIP      set START_RUNGS=\"low=1 medium=2 high=4\" and LOW_STEPUP_AFTER=2 in harness/config.sh: low-risk tasks (copy, styles, simple UI wiring) then start on the cheapest rung of MODEL_LADDER and step up by themselves when they fail"
  [ -n "$QUICK_TEST_COMMAND" ] || echo "TIP      set QUICK_TEST_COMMAND in harness/config.sh (e.g. \"npx vitest related \$HX_CHANGED --run\"): feature.sh check then runs only the tests of the changed files while building; done still runs the full TEST_COMMAND"
  if [ "${PARALLEL:-1}" -gt 1 ] && [ -z "$WORKTREE_SETUP" ]; then
    for f in pnpm-lock.yaml:"pnpm install --frozen-lockfile --prefer-offline" package-lock.json:"npm ci --prefer-offline" yarn.lock:"yarn install --frozen-lockfile" bun.lock:"bun install --frozen-lockfile" bun.lockb:"bun install --frozen-lockfile"; do
      [ -f "$PROJECT_DIR/${f%%:*}" ] && { s="${f#*:}"; break; }
    done
    [ -z "$s" ] || echo "TIP      set WORKTREE_SETUP=\"$s\" in harness/config.sh: each feature's worktree then has its dependencies before the first test run, instead of failing runs that cost attempts"
  fi
  return 0
}
