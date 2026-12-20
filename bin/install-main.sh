#!/usr/bin/env bash
# bin/install-main.sh — set up or upgrade a standalone Main Orchestrator (a main harness) in a folder.
#   install-main.sh <folder> [options]
#     --dry-run          show the plan, change nothing
#     --yes              apply without asking (use after reviewing a --dry-run)
#     --allow-projects   install although the folder directly contains projects. Its AGENTS.md and
#                        CLAUDE.md are then loaded into every project below it (Claude Code)
#
# It copies the core files only: bin/, package/, .claude/ (without local settings), hm.cmd, AGENTS.md,
# CLAUDE.md, INSTALL.md, .gitignore and .gitattributes (keeps the scripts runnable in a Windows clone).
# brain/ is created empty. This one's brain is never copied, and an existing brain/ in the folder is
# never touched. On an upgrade every replaced file is first saved in .upgrade-backup/, and files you
# added stay; its own global checks stay too, and only new ones are added. It never commits, and never installs on top of files it did not write.
set -u
set -o pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

T=""; YES="no"; DRY="no"; PROJECTS_OK="no"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY="yes"; shift;;
    --yes) YES="yes"; shift;;
    --allow-projects) PROJECTS_OK="yes"; shift;;
    -h|--help) sed -n '2,13p' "${BASH_SOURCE[0]}"; exit 0;;
    -*) die "unknown option $1";;
    *) [ -z "$T" ] || die "one folder at a time"; T="$1"; shift;;
  esac
done
[ -n "$T" ] || die "usage: install-main.sh <folder> [--dry-run] [--yes] [--allow-projects]"

# ---- the folder (it may not exist yet; its parent must, so a typing slip is caught) ----
command -v cygpath >/dev/null 2>&1 && T="${T//\\//}"
if [ -d "$T" ]; then T="$(abs_dir "$T")"
else
  [ ! -e "$T" ] || die "not a folder: $T"
  parent="$(dirname "$T")"
  [ -d "$parent" ] || die "the folder $parent does not exist. Check the path, or create it first. Nothing changed."
  parent="$(abs_dir "$parent")"; T="${parent%/}/$(basename "$T")"
fi
# -ef compares the folders themselves, so another letter case or a link on the path does not matter.
[ "$T" -ef "$MAIN_DIR" ] && die "that is this Main Orchestrator itself. To upgrade it, run install-main from a newer copy. Nothing changed."
up="$(dirname "$T")"
while :; do
  [ "$up" -ef "$MAIN_DIR" ] && die "$T is inside this Main Orchestrator ($MAIN_DIR). Choose a folder outside it. Nothing changed."
  next="$(dirname "$up")"; [ "$next" != "$up" ] || break; up="$next"
done

VERSION="$(pkg_version)"
MODE="install"; is_main "$T" && MODE="upgrade"
WARN=""

if [ "$MODE" = "upgrade" ]; then
  OLDVER="$(tr -d ' \r\n' < "$T/package/harness/VERSION")"
  version_lt "$VERSION" "$OLDVER" && die "the Main Orchestrator in $T is newer ($OLDVER) than this one ($VERSION). Nothing changed."
else
  # ---- poka-yoke: a project is not a place for it, and a folder of projects gets it in its own folder ----
  if is_ours "$T" || [ "$(detect_stack "$T")" != "unknown" ]; then
    die "$T is a project. A Main Orchestrator goes in a folder of its own next to the projects, for example $(dirname "$T")/Harness. Nothing changed."
  fi
  found=""; other=""
  for child in "$T"/*/; do
    child="${child%/}"; [ -d "$child" ] || continue
    if is_main "$child"; then other="${other:-$child}"; continue; fi
    if [ -e "$child/.git" ] || [ -f "$child/harness/VERSION" ] || [ "$(detect_stack "$child")" != "unknown" ]; then
      found="$found${found:+, }$(basename "$child")"
    fi
  done
  if [ "$PROJECTS_OK" != "yes" ]; then
    [ -z "$other" ] || die "$T already has a Main Orchestrator: $other. Use or upgrade that one (install-main \"$other\"). Nothing changed."
    [ -z "$found" ] || die "$T directly contains projects ($found). Recommended: give the Main Orchestrator its own folder next to them: install-main \"$T/Harness\". To put it in $T anyway, pass --allow-projects: Claude Code then loads its AGENTS.md and CLAUDE.md into every project below. Nothing changed."
  fi
  [ -z "$found$other" ] || WARN="  ! Claude Code will load this AGENTS.md and CLAUDE.md into every project below $T
"
fi

# ---- plan ----
for f in bin package .claude hm.cmd AGENTS.md CLAUDE.md INSTALL.md .gitignore .gitattributes; do
  [ -e "$MAIN_DIR/$f" ] || die "this Main Orchestrator is not complete: $MAIN_DIR/$f is missing. Nothing changed."
done
W="$(mktemp -d)" || die "cannot create a temporary folder"
trap 'rm -rf "$W"' EXIT
# core_files <dir> -> its core files, one per line; local settings, worktrees and temporary files left out
core_files() {
  ( cd "$1" && find bin package .claude hm.cmd AGENTS.md CLAUDE.md INSTALL.md .gitignore .gitattributes \
      -type f ! -name '*.tmp' ! -name '*.local.json' ! -path '.claude/worktrees/*' 2>/dev/null ) | LC_ALL=C sort
}
core_files "$MAIN_DIR" > "$W/src"
: > "$W/dst"; if [ -d "$T" ]; then core_files "$T" > "$W/dst"; fi   # find fails when a name is missing: that is fine
LC_ALL=C comm -23 "$W/src" "$W/dst" > "$W/create"
LC_ALL=C comm -13 "$W/src" "$W/dst" > "$W/extra"
LC_ALL=C comm -12 "$W/src" "$W/dst" > "$W/both"
# sums <dir> -> "checksum size path" of the files both have, from one cksum run (slow starts on Windows)
sums() { ( cd "$1" && tr '\n' '\0' < "$W/both" | xargs -0 cksum -- ); }
: > "$W/update"
if [ -s "$W/both" ]; then
  sums "$MAIN_DIR" > "$W/a" && sums "$T" > "$W/b" || die "could not read the files. Nothing changed."
  # A file that differs only in line endings (a Windows checkout) is not a change.
  LC_ALL=C comm -23 <(LC_ALL=C sort "$W/a") <(LC_ALL=C sort "$W/b") | sed -E 's/^[0-9]+ [0-9]+ //' | LC_ALL=C sort > "$W/diff"
  while IFS= read -r f; do same_file "$MAIN_DIR/$f" "$T/$f" || printf '%s\n' "$f" >> "$W/update"; done < "$W/diff"
fi
# Its global checks are its own (its sync promoted them): an upgrade only adds the causes it never had.
GC="package/harness/global-checks.tsv"
if [ "$MODE" = "upgrade" ] && grep -Fxq "$GC" "$W/update"; then
  { check_lines "$T/$GC"; check_lines "$T/brain/promoted-checks.tsv"; } | cut -f 1 > "$W/causes"
  check_lines "$MAIN_DIR/$GC" | awk -F '\t' -v kf="$W/causes" 'BEGIN { while ((getline l < kf) > 0) have[l] = 1 } !($1 in have)' > "$W/gcnew"
  if [ -s "$W/gcnew" ]; then
    { cat "$T/$GC"; [ -z "$(tail -c 1 "$T/$GC")" ] || echo; cat "$W/gcnew"; } > "$W/gc"
  else grep -Fxv "$GC" "$W/update" > "$W/u"; mv "$W/u" "$W/update"; fi
fi
if [ "$MODE" = "install" ] && [ -s "$W/update" ]; then
  die "$T already has files with these names that are not from a Main Orchestrator: $(tr '\n' ' ' < "$W/update")- they would be overwritten. Choose an empty folder. Nothing changed."
fi
NEWBRAIN="no"; [ -e "$T/brain" ] || NEWBRAIN="yes"

if [ "$MODE" = "upgrade" ]; then echo "Main Orchestrator $OLDVER -> $VERSION in $T  (upgrade)"
else echo "Main Orchestrator $VERSION -> $T  (install)"; fi
[ -z "$WARN" ] || printf 'Warnings:\n%s' "$WARN"
if [ ! -s "$W/create" ] && [ ! -s "$W/update" ] && [ "$NEWBRAIN" = "no" ]; then
  echo "Nothing to change: already installed and up to date."; exit 0
fi
echo "Plan:"
if [ "$MODE" = "install" ]; then
  awk '{ n = split($0, p, "/"); k = n > 1 ? p[1] "/" : $0; if (!(k in c)) o[++m] = k; c[k]++ }
    END { for (i = 1; i <= m; i++) print "  create  " o[i] (o[i] ~ /\/$/ ? "  (" c[o[i]] " files)" : "") }' "$W/create"
else
  sed 's/^/  create  /' "$W/create"; sed 's/^/  update  /' "$W/update"
fi
if [ "$NEWBRAIN" = "yes" ]; then echo "  create  brain/  (empty: no projects, no lessons; this one's brain is not copied)"
else echo "  keep    brain/  (yours: not touched)"; fi
if [ "$MODE" = "upgrade" ] && [ -s "$W/extra" ]; then
  echo "Kept (not part of $VERSION: yours, or left from an older version):"; sed 's/^/  - /' "$W/extra"
fi
[ ! -s "$W/update" ] || echo "Each updated file is first saved in .upgrade-backup/; copy back what you changed yourself."

if [ "$DRY" = "yes" ]; then echo "Dry run: nothing was changed."; exit 0; fi
if [ "$YES" != "yes" ]; then
  if [ -t 0 ]; then
    printf 'Apply this plan? [y/N] '; read -r answer
    case "$answer" in y|Y|yes|YES) ;; *) echo "Cancelled; nothing was changed."; exit 3;; esac
  else
    echo "Not applied. Review the plan, then re-run with --yes."; exit 3
  fi
fi

# ---- apply ----
# copy_list <from> <to> <list> — tar replaces a file instead of writing into it, so a running script is safe
copy_list() { tar -C "$1" -cf - -T "$3" | tar -C "$2" -xf -; }
mkdir -p "$T" || die "cannot create $T"
BACKUP=""
if [ -s "$W/update" ]; then
  BACKUP=".upgrade-backup/$OLDVER-$(date +%Y%m%d-%H%M%S)-$$"
  mkdir -p "$T/$BACKUP" && copy_list "$T" "$T/$BACKUP" "$W/update" || die "could not save the old files in $T/$BACKUP. No file was replaced."
fi
cat "$W/create" "$W/update" > "$W/all"
if [ -s "$W/all" ]; then
  copy_list "$MAIN_DIR" "$T" "$W/all" || die "copying failed part way. Run the same command again to finish.${BACKUP:+ The old files are in $T/$BACKUP.}"
fi
[ ! -f "$W/gc" ] || cp "$W/gc" "$T/$GC" || die "could not write $T/$GC. The old one is in $T/$BACKUP."
[ "$NEWBRAIN" = "no" ] || mkdir "$T/brain" || die "cannot create $T/brain"

WT="$T"; command -v cygpath >/dev/null 2>&1 && WT="$(cygpath -w "$T" 2>/dev/null || echo "$T")"
echo
echo "Done: Main Orchestrator $VERSION in $WT"
[ -z "$BACKUP" ] || echo "The replaced files are in $BACKUP/ there."
echo "Next: open a terminal, and type:"
echo "    cd \"$WT\""
echo "    claude"
echo "then type /harness to open its menu. Nothing was committed."
exit 0
