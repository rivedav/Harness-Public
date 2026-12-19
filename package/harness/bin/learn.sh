#!/usr/bin/env bash
# harness/bin/learn.sh — record one lesson in harness/memory/lessons.md.
#   learn.sh "lesson"
#   learn.sh --tag testing "lesson"
#   learn.sh --cause <root-cause> [--paths "src/a/ b.ts"] "lesson"
#   learn.sh --global "lesson that applies to every project"
# A --global lesson is copied to the main harness the next time its sync runs.
# Recording a new lesson clears a "lesson due" left by a rollback, a REJECT or a finding.
# A lesson due from a finding (or, with the final check on, a REJECT) needs its root cause: --cause <tag>.
# When two lessons share a cause, an automatic check is proposed (memory/check-proposals.md):
#   learn.sh check propose <cause> "<one-line command>" "why"   (the AI drafts it)
#   learn.sh check approve <cause>                             (the USER's decision only)
#   learn.sh check reject <cause> "why"
#   learn.sh check list
# Approved checks are lines  cause<TAB>command<TAB>date  in harness/checks.tsv; feature.sh and
# batch.sh run them after the tests. This script only stores a command; it never runs one.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)
state_lock

PROPOSALS="$HARNESS_DIR/memory/check-proposals.md"
CHECKS_TSV="$HARNESS_DIR/checks.tsv"

die() { echo "learn.sh: $*" >&2; exit 1; }
# cause_ok <tag> — kebab-case, 3 to 40 characters, not "general".
cause_ok() {
  [ "${#1}" -ge 3 ] && [ "${#1}" -le 40 ] && [ "$1" != "general" ] \
    && printf '%s' "$1" | grep -qE '^[a-z0-9]+(-[a-z0-9]+)*$'
}
CAUSE_RULE='a cause is kebab-case, 3 to 40 characters (letters, digits, single dashes), not "general", e.g. missing-tenant-filter'
oneline() { printf '%s' "$1" | tr '\n\t\r' '   ' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//'; }
proposal_has() { [ -f "$PROPOSALS" ] && tr -d '\r' < "$PROPOSALS" | grep -Fxq -- "## $1"; }
check_has()    { [ -f "$CHECKS_TSV" ] && tr -d '\r' < "$CHECKS_TSV" | awk -F '\t' -v c="$1" '$1 == c { f = 1 } END { exit !f }'; }
# proposal_field <cause> <Field> — the value of "Field: ..." inside the cause's block.
proposal_field() {
  [ -f "$PROPOSALS" ] || return 0
  tr -d '\r' < "$PROPOSALS" | awk -v h="## $1" -v f="$2: " '
    $0 == h { inb = 1; next } /^## / { inb = 0 }
    inb && index($0, f) == 1 { print substr($0, length(f) + 1); exit }'
}
# proposal_set <cause> <Field> <value> — set (or add) one field inside the cause's block.
proposal_set() {
  local tmp="$PROPOSALS.tmp.$$"
  tr -d '\r' < "$PROPOSALS" | PV="$3" awk -v h="## $1" -v f="$2: " '
    BEGIN { v = ENVIRON["PV"] }   # not -v: awk would turn backslashes in a command into escapes
    function flush() { if (inb && !done) print f v; done = 1 }
    $0 == h { print; inb = 1; done = 0; next }
    /^## / { flush(); inb = 0 }
    inb && index($0, f) == 1 { if (!done) print f v; done = 1; next }
    inb && /^$/ && !done { flush() }
    { print }
    END { flush() }' > "$tmp" && mv "$tmp" "$PROPOSALS"
}
# cause_lessons <cause> — ids of the project lessons recorded with this cause.
cause_lessons() { lesson_lines "$LESSONS" | awk -F ' [|] ' -v c="$1" '$4 == c { sub(/^- /, "", $1); printf "%s%s", (n++ ? " " : ""), $1 }'; }
proposal_new() { # <cause> — append a "proposed" block
  [ -f "$PROPOSALS" ] || printf '# Check proposals\n\nAutomatic checks proposed because a root cause came back. Only the user approves one\n(bash harness/bin/learn.sh check approve <cause>); approved checks go to harness/checks.tsv.\n' > "$PROPOSALS"
  printf '\n## %s\nLessons: %s\nDate: %s\nStatus: proposed\n' "$1" "$(cause_lessons "$1")" "$(today)" >> "$PROPOSALS"
}

# ---- learn.sh check ... ----
if [ "${1:-}" = "check" ]; then
  sub="${2:-}"; cause="${3:-}"
  CHECK_USAGE='usage: learn.sh check propose <cause> "<one-line command>" "why" | approve <cause> | reject <cause> "why" | list'
  case "$sub" in
    list)
      found=""
      if [ -f "$PROPOSALS" ]; then
        rows="$(tr -d '\r' < "$PROPOSALS" | awk '
          /^## / { if (c != "") printf "%-30s %-28s %s\n", c, s, cmd; c = substr($0, 4); s = "-"; cmd = "(no command yet)"; next }
          /^Status: / { s = substr($0, 9) } /^Command: / { cmd = substr($0, 10) }
          END { if (c != "") printf "%-30s %-28s %s\n", c, s, cmd }')"
        if [ -n "$rows" ]; then echo "Proposals (memory/check-proposals.md):"; printf '%s\n' "$rows" | sed 's/^/  /'; found=1; fi
      fi
      if [ -s "$CHECKS_TSV" ]; then
        echo "Approved checks (harness/checks.tsv), run after the tests:"
        tr -d '\r' < "$CHECKS_TSV" | awk -F '\t' 'NF >= 2 { printf "  %-30s %s\n", $1, $2 }'; found=1
      fi
      [ -n "$found" ] || echo "No check proposals and no approved checks."
      exit 0;;
    propose)
      cmd="${4:-}"; why="$(oneline "${5:-}")"
      [ -n "$cause" ] && [ -n "$cmd" ] && [ -n "$why" ] || die "$CHECK_USAGE"
      cause_ok "$cause" || die "$CAUSE_RULE"
      case "$cmd" in *$'\n'*|*$'\t'*|*$'\r'*) die "the command must be one line, without tabs";; esac
      [ -n "$(oneline "$cmd")" ] || die "the command is empty"
      check_has "$cause" && die "a check for $cause is already approved (harness/checks.tsv)"
      if proposal_has "$cause"; then
        st="$(proposal_field "$cause" Status)"
        case "$st" in proposed*|"") ;; *) die "the proposal for $cause is $st; nothing changed";; esac
      else proposal_new "$cause"; fi
      proposal_set "$cause" Command "$cmd"; proposal_set "$cause" Why "$why"
      log_event check_propose "$cause"
      echo "Proposed a check for $cause: $cmd"
      echo "It is NOT active. Show it to the user; only the user decides: bash harness/bin/learn.sh check approve $cause"
      echo "(or: bash harness/bin/learn.sh check reject $cause \"why\")"
      exit 0;;
    approve)
      [ -n "$cause" ] || die "$CHECK_USAGE"
      cause_ok "$cause" || die "$CAUSE_RULE"
      check_has "$cause" && die "the check for $cause is already approved"
      proposal_has "$cause" || die "no proposal for $cause in harness/memory/check-proposals.md"
      st="$(proposal_field "$cause" Status)"
      case "$st" in proposed*) ;; *) die "the proposal for $cause is $st; only a proposed check can be approved";; esac
      cmd="$(proposal_field "$cause" Command)"
      [ -n "$cmd" ] || die "the proposal for $cause has no command yet: bash harness/bin/learn.sh check propose $cause \"<command>\" \"why\""
      case "$cmd" in *$'\t'*) die "the stored command for $cause holds a tab; propose it again";; esac
      echo "Approving an automatic check is the user's decision; an AI runs this only when the user asked for it."
      printf '%s\t%s\t%s\n' "$cause" "$cmd" "$(now)" >> "$CHECKS_TSV"
      proposal_set "$cause" Status "approved $(today)"
      log_event check_approve "$cause"; score check_approve "-" "$cause"
      echo "Approved: $cause. From now on 'done' and the final test run also run: $cmd"
      exit 0;;
    reject)
      why="$(oneline "${4:-}")"
      [ -n "$cause" ] && [ -n "$why" ] || die "$CHECK_USAGE"
      cause_ok "$cause" || die "$CAUSE_RULE"
      if check_has "$cause"; then
        tmp="$CHECKS_TSV.tmp.$$"
        tr -d '\r' < "$CHECKS_TSV" | awk -F '\t' -v c="$cause" '$1 != c' > "$tmp" && mv "$tmp" "$CHECKS_TSV"
        echo "Removed the approved check for $cause from harness/checks.tsv."
      fi
      proposal_has "$cause" || proposal_new "$cause"
      proposal_set "$cause" Status "rejected $(today): $why"
      log_event check_reject "$cause"
      echo "Rejected: $cause. It will not be proposed again."
      exit 0;;
    *) die "$CHECK_USAGE";;
  esac
fi

# ---- learn.sh [options] "lesson" ----
scope="project"; tag="general"; text=""; cause=""; paths=""; tagset=""
while [ $# -gt 0 ]; do
  case "$1" in
    --global) scope="global"; shift;;
    --tag) tag="$(printf '%s' "${2:-general}" | tr -c 'A-Za-z0-9_-' '-')"; tagset=1; shift 2 || shift;;
    --cause) cause="${2:-}"; shift 2 || shift;;
    --paths) paths="$(oneline "${2:-}" | tr -d '|[]')"; shift 2 || shift;;
    --) shift; text="${1:-}"; break;;
    -*) echo "learn.sh: unknown option $1" >&2; exit 1;;
    *) text="$1"; shift;;
  esac
done
if [ -n "$cause" ]; then
  [ -z "$tagset" ] || die "use --cause or --tag, not both"
  cause_ok "$cause" || die "$CAUSE_RULE"
  tag="$cause"
fi

# One line, no column separators inside the text.
text="$(oneline "$text" | sed -e 's/ | / \/ /g')"
[ -n "$text" ] || { echo 'usage: learn.sh [--global] [--tag TAG | --cause CAUSE [--paths "a/ b.ts"]] "lesson"' >&2; exit 1; }
[ -z "$paths" ] || text="$text [paths: $paths]"

due="$(lesson_due)"
# A finding always needs its root cause; a REJECT only with the final check on (older modes as before).
needcause=""
case "$due" in
  *finding*) needcause="yes";;
  *REJECT*) [ "${REVIEW_GRANULARITY:-}" = "final_check" ] && [ "${PARALLEL:-1}" -gt 1 ] && needcause="yes";;
esac
if [ -z "$cause" ] && [ -n "$needcause" ]; then
  case "$due" in
    *) die "a lesson is due ($due). Record the root cause: --cause <tag>, e.g. bash harness/bin/learn.sh --cause missing-input-check [--paths \"src/a/\"] \"lesson\"";;
  esac
fi

mkdir -p "$HARNESS_DIR/memory"
[ -f "$LESSONS" ] || printf '# Project lessons\n\n' > "$LESSONS"

if lesson_known "$text"; then
  echo "Already recorded; nothing added."
  [ -n "$due" ] && echo "A lesson is still due ($due). Record what is new about this failure."
  exit 0
fi
if old="$(lesson_retired "$text")"; then
  echo "This lesson was retired by curate.sh; nothing added:"
  echo "  $old"
  [ -n "$due" ] && echo "A lesson is still due ($due)."
  exit 0
fi

id="$(next_lesson_id)"
printf -- '- %s | %s | %s | %s | %s\n' "$id" "$(today)" "$scope" "$tag" "$text" >> "$LESSONS"
log_event lesson "$id $scope"
score lesson "$id" "$scope"
if [ -n "$due" ]; then rm -f "$LESSON_DUE"; echo "Recorded $id ($scope). Lesson due for $due: cleared."
else echo "Recorded $id ($scope)."; fi

# The same root cause twice: propose an automatic check (once per cause).
if [ -n "$cause" ]; then
  ids="$(cause_lessons "$cause")"
  set -- $ids
  if [ "$#" -ge 2 ] && ! proposal_has "$cause" && ! check_has "$cause"; then
    proposal_new "$cause"
    log_event check_due "$cause $ids"
    echo
    echo "The root cause '$cause' came back ($ids). Propose an automatic check to the user:"
    echo "  1. draft it:  bash harness/bin/learn.sh check propose $cause \"<one-line command that fails when it happens again>\" \"why\""
    echo "  2. the USER decides: bash harness/bin/learn.sh check approve $cause   (or: check reject $cause \"why\")"
    echo "Recorded in harness/memory/check-proposals.md."
  fi
fi
