#!/usr/bin/env bash
# bin/sync-all.sh — sync, then bring every idle registered project to this main harness's version and global checks.
#   sync-all.sh                     show the plan (changes nothing)
#   sync-all.sh --yes               apply it
#   sync-all.sh --only "A,B"        only these projects;  --skip "C" all but these
#                                   (the others are still read, never written)
#
# A busy project is read (its lessons and approved checks count) but never written: an AI session in the last
# minutes, an open batch or integration branch, a feature in progress or parked, or uncommitted changes outside
# harness/. It is listed with the reason; run this again when it is idle. Nothing is committed: the commit command
# of each upgraded project is printed.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
BIN="$(dirname "${BASH_SOURCE[0]}")"

YES="no"; ONLY=""; SKIP=""
while [ $# -gt 0 ]; do
  case "$1" in
    --yes) YES="yes"; shift;;
    --dry-run) YES="no"; shift;;
    --only) [ $# -ge 2 ] || die "--only needs a value"; ONLY="$2"; shift 2;;
    --skip) [ $# -ge 2 ] || die "--skip needs a value"; SKIP="$2"; shift 2;;
    -h|--help) sed -n '2,12p' "${BASH_SOURCE[0]}"; exit 0;;
    *) die "unknown option $1 (--yes | --only LIST | --skip LIST). Nothing changed.";;
  esac
done
VERSION="$(pkg_version)"
NL='
'

echo "== 1. Sync: lessons, catalog and approved global checks =="
OUTF="$(mktemp)" || die "cannot create a temporary file"
trap 'rm -f "$OUTF"' EXIT
set -- --idle-only --only "$ONLY" --skip "$SKIP"; [ "$YES" = "yes" ] || set -- "$@" --dry-run
bash "$BIN/sync.sh" "$@" < /dev/null > "$OUTF"; rc=$?; cat "$OUTF"
[ $rc -eq 0 ] || die "sync failed (see above). No project was upgraded."
NEWCHK="$(grep -c '^would promote check:' "$OUTF")"

echo
echo "== 2. Upgrade the idle projects to $VERSION =="
DONE=""; SAME=""; LEFT=""; COMMIT=""; RED=""
# commit_line <dir> — the command that saves the harness files there; nothing when there is nothing to save
commit_line() {
  local d="$1" f; set -- harness; for f in AGENTS.md CLAUDE.md; do [ ! -f "$d/$f" ] || set -- "$@" "$f"; done
  [ -z "$(GIT_OPTIONAL_LOCKS=0 git -C "$d" status --porcelain -- "$@" 2>/dev/null)" ] \
    || COMMIT="$COMMIT  git -C \"$d\" add -- $* && git -C \"$d\" commit -m \"harness: upgrade to $VERSION\" -- $*$NL"
}
while IFS="$(printf '\t')" read -r name path version installed; do
  [ -n "$name" ] || continue
  if [ -n "$ONLY" ] && ! in_list "$name" "$ONLY"; then LEFT="$LEFT  - $name: not in --only$NL"; continue; fi
  if in_list "$name" "$SKIP"; then LEFT="$LEFT  - $name: in --skip$NL"; continue; fi
  dir="$(reg_resolve "$path")"
  busy_reason "$dir"
  if [ -n "$REPLY" ]; then LEFT="$LEFT  - $name: $REPLY$NL"; [ "$REPLY" != "$UNSAVED_UPGRADE" ] || commit_line "$dir"; continue; fi
  how="--dry-run"; [ "$YES" = "no" ] || how="--yes"
  echo "-- $name"
  if ! bash "$BIN/install.sh" "$dir" "$how" < /dev/null > "$OUTF" 2>&1; then
    sed 's/^/   /' "$OUTF"; LEFT="$LEFT  - $name: the installer stopped (see its message above)$NL"; continue
  fi
  if grep -q '^Nothing to change' "$OUTF"; then echo "   already up to date"; SAME="$SAME  - $name$NL"
  else
    awk '/^Plan/ { on = 1 } /^(Notes|Kept|Dry run)/ && on { on = 0 } on || /^  !/ { print "   " $0 } /^Applied/ { exit }' "$OUTF"
    if [ "$YES" = "yes" ]; then
      ! grep '^NOT READY' "$OUTF" || RED="$RED  - $name$NL"
      bash "$BIN/install.sh" "$dir" --dry-run < /dev/null 2>&1 | awk '/^Kept/ { on = 1 } on { print "   " $0 }'
    else awk '/^Kept/ { on = 1 } /^Dry run/ { on = 0 } on { print "   " $0 }' "$OUTF"; fi
    DONE="$DONE  - $name$NL"
  fi
  # Harness files wait for a commit: after this run, or left from an earlier one.
  [ "$YES" = "no" ] || commit_line "$dir"
done <<EOF
$(reg_list)
EOF

echo
if [ "$YES" = "yes" ]; then echo "Upgraded:"; else echo "Would be upgraded (plan above):"; fi
printf '%s' "${DONE:-  (none)$NL}"
[ -z "$SAME" ] || printf 'Already up to date:\n%s' "$SAME"
[ "$NEWCHK" -eq 0 ] || echo "Every idle project would also get the $NEWCHK new global check(s) named in step 1, those listed as up to date too."
echo "Left alone:"; printf '%s' "${LEFT:-  (none)$NL}"
[ -z "$RED" ] || printf 'Upgraded, but the health check is not READY (often tests that already failed):\n%s' "$RED"
[ -z "$COMMIT" ] || printf 'Not committed yet (look at the changes first). In team mode no feature starts there until these are saved:\n%s' "$COMMIT"
if [ "$YES" = "no" ]; then echo "Nothing was changed. To apply: run again with --yes."; fi
exit 0
