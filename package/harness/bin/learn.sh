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
#   learn.sh check propose [--scope global|project|workflow] <cause> "<one-line command>" "why"   (the AI drafts it)
#       project (default): only this project. global: every project. workflow: better fixed in a script or document.
#   learn.sh check approve [--global] <cause> ["<command>"]    (the USER's decision only)
#       active here at once; --global: the main harness's sync also gives it to every project.
#       With a command: that one instead of the proposed (or the approved) one.
#   learn.sh check dismiss <cause> "what was fixed"            (no check needed; proposed again if the cause comes back)
#   learn.sh check reject <cause> "why"                        (never proposed again; removes an approved one)
#   learn.sh check list
# Approved checks are lines  cause<TAB>command<TAB>date[<TAB>global]  in harness/checks.tsv; feature.sh and
# batch.sh run them after the tests. This script only stores a command; it never runs one.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)
state_lock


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
  [ -f "$PROPOSALS" ] || printf '# Check proposals\n\nAutomatic checks proposed because a root cause came back. Only the user approves one\n(bash harness/bin/learn.sh check approve [--global] <cause>); approved checks go to harness/checks.tsv.\n' > "$PROPOSALS"
  printf '\n## %s\nLessons: %s\nDate: %s\nScope: project\nStatus: proposed\n' "$1" "$(cause_lessons "$1")" "$(today)" >> "$PROPOSALS"
}
# check_put <cause> <command> <""|global> — write the approved line, in the place of an older one of that cause.
check_put() {
  local tmp="$CHECKS_TSV.tmp.$$"
  { [ ! -f "$CHECKS_TSV" ] || tr -d '\r' < "$CHECKS_TSV" | awk -F '\t' -v c="$1" '$1 != c'
    printf '%s\t%s\t%s%s\n' "$1" "$2" "$(now)" "${3:+$'\t'$3}"; } > "$tmp" && mv "$tmp" "$CHECKS_TSV"
}
check_field() { tr -d '\r' < "$CHECKS_TSV" | awk -F '\t' -v c="$1" -v n="$2" '$1 == c { print $n; exit }'; }
one_line_cmd() {
  case "$1" in *$'\n'*|*$'\t'*|*$'\r'*) die "the command must be one line, without tabs";; esac
  [ -n "$(oneline "$1")" ] || die "the command is empty"
}
# private_cmd <command> — it names a folder of this computer, or this project: no use, and not public, elsewhere.
private_cmd() {
  printf '%s' "$1" | grep -qE '(^|[^A-Za-z0-9_.])(/(home|Users|root|mnt|opt|srv|var|tmp|etc|data|private|Volumes|usr/local)/|/[A-Za-z]/[A-Za-z]|~/|[A-Za-z]:[\\/])' && { REPLY="an absolute path"; return 0; }
  local n="${PROJECT_DIR##*/}"
  [ "${#n}" -ge 4 ] && printf '%s' "$1" | N="$n" awk 'BEGIN { n = tolower(ENVIRON["N"]) } {
      s = " " tolower($0) " "; while ((i = index(s, n)) > 0) { if (substr(s, i - 1, 1) !~ /[a-z0-9]/ && substr(s, i + length(n), 1) !~ /[a-z0-9]/) f = 1; s = " " substr(s, i + length(n)) } } END { exit !f }' \
    && { REPLY="this project's name"; return 0; }
  return 1
}

# ---- learn.sh check ... ----
if [ "${1:-}" = "check" ]; then
  sub="${2:-}"; shift; [ $# -eq 0 ] || shift
  CHECK_USAGE='usage: learn.sh check propose [--scope global|project|workflow] <cause> "<one-line command>" "why" | approve [--global] <cause> ["<command>"] | dismiss <cause> "what was fixed" | reject <cause> "why" | list'
  wide=""; pscope=""
  # The options may stand anywhere, so "approve <cause> --global" never stores "--global" as the command.
  na=$#
  while [ "$na" -gt 0 ]; do
    a="$1"; shift; na=$(( na - 1 ))
    case "$a" in
      --global) [ "$sub" = approve ] || die "$CHECK_USAGE"; wide="global";;
      --scope) [ "$sub" = propose ] && [ "$na" -gt 0 ] || die "$CHECK_USAGE"
        pscope="$1"; shift; na=$(( na - 1 ))
        case "$pscope" in global|project|workflow) ;; *) die "--scope is global, project or workflow";; esac;;
      --*) die "$CHECK_USAGE";;
      *) set -- "$@" "$a";;
    esac
  done
  case "$sub" in propose) na=3;; *) na=2;; esac
  [ $# -le "$na" ] || die "$CHECK_USAGE"
  cause="${1:-}"
  case "$sub" in
    list)
      found=""
      if [ -f "$PROPOSALS" ]; then
        rows="$(tr -d '\r' < "$PROPOSALS" | awk '
          function out() { if (c != "") printf "%-30s %-9s %-28s %s\n", c, sc, s, cmd }
          /^## / { out(); c = substr($0, 4); s = "-"; sc = "project"; cmd = "(no command yet)"; next }
          /^Status: / { s = substr($0, 9) } /^Scope: / { sc = substr($0, 8) } /^Command: / { cmd = substr($0, 10) }
          END { out() }')"
        if [ -n "$rows" ]; then echo "Proposals (memory/check-proposals.md):"; printf '%s\n' "$rows" | sed 's/^/  /'; found=1; fi
      fi
      _checks_load
      [ "$CK_N" -eq 0 ] || { echo "Approved checks, run after the tests (project: harness/checks.tsv; global: harness/global-checks.tsv):"; found=1; }
      for (( i = 0; i < CK_N; i++ )); do printf '  %-30s %-9s %s\n' "${CK_CAUSE[i]}" "${CK_FROM[i]}" "${CK_CMD[i]}"; done
      [ -n "$found" ] || echo "No check proposals and no approved checks."
      exit 0;;
    propose)
      cmd="${2:-}"; why="$(oneline "${3:-}")"
      [ -n "$cause" ] && [ -n "$cmd" ] && [ -n "$why" ] || die "$CHECK_USAGE"
      cause_ok "$cause" || die "$CAUSE_RULE"
      one_line_cmd "$cmd"
      check_has "$cause" && die "a check for $cause is already approved (harness/checks.tsv)"
      if proposal_has "$cause"; then
        st="$(proposal_field "$cause" Status)"
        case "$st" in proposed*|"") ;; *) die "the proposal for $cause is $st; nothing changed";; esac
      else proposal_new "$cause"; fi
      [ -n "$pscope" ] || pscope="$(proposal_field "$cause" Scope)"; pscope="${pscope:-project}"
      proposal_set "$cause" Scope "$pscope"
      proposal_set "$cause" Command "$cmd"; proposal_set "$cause" Why "$why"
      log_event check_propose "$cause $pscope"
      echo "Proposed a check for $cause (scope: $pscope): $cmd"
      echo "It is NOT active. Show it to the user with its reason and ask: Global, Project or Dismiss. Only the user decides:"
      echo "  bash harness/bin/learn.sh check approve --global $cause    (every project)"
      echo "  bash harness/bin/learn.sh check approve $cause             (only this one)"
      echo "  bash harness/bin/learn.sh check dismiss $cause \"what was fixed\"    (or: check reject $cause \"why\")"
      exit 0;;
    approve)
      [ -n "$cause" ] || die "$CHECK_USAGE"
      cause_ok "$cause" || die "$CAUSE_RULE"
      cmd="${2:-}"; [ $# -lt 2 ] || one_line_cmd "$cmd"
      if check_has "$cause"; then
        # Already approved: the user widens it to every project, or changes its command.
        old="$(check_field "$cause" 2)"; oldwide="$(check_field "$cause" 4)"
        [ -n "$cmd" ] && [ "$cmd" != "$old" ] || { [ -n "$wide" ] && [ "$oldwide" != global ]; } \
          || die "the check for $cause is already approved${oldwide:+ (for every project)}"
        [ -n "$cmd" ] || cmd="$old"
        proposal_has "$cause" || proposal_new "$cause"
      else
        if ! proposal_has "$cause"; then
          # The user's own line in the place of a global check that does not fit this project needs no proposal.
          [ -n "$cmd" ] && gcheck_has "$cause" || die "no proposal for $cause in harness/memory/check-proposals.md"
          proposal_new "$cause"
        fi
        st="$(proposal_field "$cause" Status)"
        # With a command of their own the user also decides again on a rejected or dismissed cause.
        case "$st" in proposed*) ;; *) [ -n "$cmd" ] || die "the proposal for $cause is $st; only a proposed check can be approved, or give the command: learn.sh check approve $cause \"<command>\"";; esac
        [ -n "$cmd" ] || cmd="$(proposal_field "$cause" Command)"
        [ -n "$cmd" ] || die "the proposal for $cause has no command yet: bash harness/bin/learn.sh check propose $cause \"<command>\" \"why\""
        case "$cmd" in *$'\t'*) die "the stored command for $cause holds a tab; propose it again";; esac
      fi
      if [ -n "$wide" ] && private_cmd "$cause $cmd"; then
        die "the cause or the command of $cause holds $REPLY, so it does not fit every project. Nothing changed. Give one that can: bash harness/bin/learn.sh check approve --global $cause \"<command>\", or approve it for this project only (without --global)"
      fi
      echo "Approving an automatic check is the user's decision; an AI runs this only when the user asked for it."
      check_put "$cause" "$cmd" "$wide"
      proposal_set "$cause" Command "$cmd"; proposal_set "$cause" Scope "${wide:-project}"
      if [ -n "$wide" ]; then proposal_set "$cause" Status "approved-global $(today)"; else proposal_set "$cause" Status "approved $(today)"; fi
      log_event check_approve "$cause${wide:+ global}"; score check_approve "-" "$cause"
      echo "Approved: $cause. From now on 'done' and the final test run also run: $cmd"
      if [ -n "$wide" ]; then
        echo "For every project: commit harness/checks.tsv here, then run sync-all in the main harness (sync takes only committed approvals). The command must also pass in a project where it does not apply."
      else
        ! gcheck_has "$cause" || echo "In this project it replaces the global check of the same cause."
        echo "Commit harness/checks.tsv: until then no batch closes and no feature gets a worktree."
      fi
      exit 0;;
    dismiss)
      why="$(oneline "${2:-}")"
      [ -n "$cause" ] && [ -n "$why" ] || die "$CHECK_USAGE"
      cause_ok "$cause" || die "$CAUSE_RULE"
      check_has "$cause" && die "the check for $cause is approved and running; to remove it: bash harness/bin/learn.sh check reject $cause \"why\""
      proposal_has "$cause" || die "no proposal for $cause in harness/memory/check-proposals.md"
      st="$(proposal_field "$cause" Status)"
      case "$st" in proposed*) ;; *) die "the proposal for $cause is $st; only a proposed check can be dismissed";; esac
      proposal_set "$cause" Status "dismissed $(today): $why"
      log_event check_dismiss "$cause"
      echo "Dismissed: $cause. It is proposed again only if a new lesson has the same cause."
      exit 0;;
    reject)
      why="$(oneline "${2:-}")"
      [ -n "$cause" ] && [ -n "$why" ] || die "$CHECK_USAGE"
      cause_ok "$cause" || die "$CAUSE_RULE"
      if check_has "$cause"; then
        tmp="$CHECKS_TSV.tmp.$$"
        tr -d '\r' < "$CHECKS_TSV" | awk -F '\t' -v c="$cause" '$1 != c' > "$tmp" && mv "$tmp" "$CHECKS_TSV"
        score check_reject "-" "$cause"
        echo "Removed the approved check for $cause from harness/checks.tsv."
      fi
      proposal_has "$cause" || proposal_new "$cause"
      proposal_set "$cause" Status "rejected $(today): $why"
      log_event check_reject "$cause"
      echo "Rejected: $cause. It will not be proposed again."
      ! gcheck_has "$cause" || echo "The global check for $cause still runs here. Replace it for this project: learn.sh check approve $cause \"<command>\"; or remove its line from package/harness/global-checks.tsv in the main harness, then sync-all."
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
  case "$(proposal_field "$cause" Status)" in dismissed*)
    proposal_set "$cause" Lessons "$ids"; proposal_set "$cause" Date "$(today)"; proposal_set "$cause" Status proposed
    log_event check_due "$cause $ids"
    echo
    echo "The root cause '$cause' came back after it was dismissed: the fix did not hold. It is proposed again; show it to the user:"
    echo "  bash harness/bin/learn.sh check list";;
  esac
  if [ "$#" -ge 2 ] && ! proposal_has "$cause" && ! check_has "$cause" && ! gcheck_has "$cause"; then
    proposal_new "$cause"
    log_event check_due "$cause $ids"
    echo
    echo "The root cause '$cause' came back ($ids). Propose an automatic check to the user:"
    echo "  1. draft it:  bash harness/bin/learn.sh check propose [--scope global|project|workflow] $cause \"<one-line command that fails when it happens again>\" \"why\""
    echo "  2. the USER decides: bash harness/bin/learn.sh check approve [--global] $cause   (or: check dismiss $cause \"what was fixed\", check reject $cause \"why\")"
    echo "Recorded in harness/memory/check-proposals.md."
  fi
fi
