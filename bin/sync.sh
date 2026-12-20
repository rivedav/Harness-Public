#!/usr/bin/env bash
# bin/sync.sh — the learning loop between projects and the main brain. No AI judgement involved.
#   sync.sh [--dry-run] [--idle-only] [--only LIST] [--skip LIST]
#     --idle-only   read every project, but write only in idle ones (sync-all uses it)
#     --only, --skip  read every project, but write only in these, or not in these ("A,B")
# 1. Pull:    read harness/memory/lessons.md in every registered project.
# 2. Promote: a lesson joins the main brain (brain/lessons.md) when
#               - it was recorded with --global, or
#               - the same lesson text was recorded in two or more projects.
# 3. Catalog: every requirement a project added with catalog.sh joins brain/catalog.md.
# 4. Checks:  a check the user approved with learn.sh check approve --global (marked in the project's
#             committed harness/checks.tsv) joins package/harness/global-checks.tsv; sync-all or an upgrade brings it
#             to the projects. A line removed from that file is not added again.
# 5. Push:    write the brain's lessons to harness/memory/global.md and the catalog to
#             harness/memory/catalog-global.md in every project,
#             where init.sh shows them at the start of each session.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DRY="no"; IDLE="no"; ONLY=""; SKIP=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY="yes"; shift;;
    --idle-only) IDLE="yes"; shift;;
    --only) [ $# -ge 2 ] || die "--only needs a value"; ONLY="$2"; shift 2;;
    --skip) [ $# -ge 2 ] || die "--skip needs a value"; SKIP="$2"; shift 2;;
    *) die "usage: sync.sh [--dry-run] [--idle-only] [--only LIST] [--skip LIST]. Nothing changed.";;
  esac
done
reg_init; brain_init

ALL="$BRAIN/.sync.tmp"; : > "$ALL"
PROJECTS=0; MISSING=""; NEWCAUSES=" "
while IFS="$(printf '\t')" read -r name path version installed; do
  [ -n "$name" ] || continue
  dir="$(reg_resolve "$path")"
  if ! is_ours "$dir"; then MISSING="$MISSING $name"; continue; fi
  PROJECTS=$(( PROJECTS + 1 ))
  # name <TAB> scope <TAB> tag <TAB> text
  lesson_lines "$dir/harness/memory/lessons.md" \
    | HX_NAME="$name" awk '{ n = split($0, p, " [|] "); text = p[5]; for (i = 6; i <= n; i++) text = text " | " p[i]
             printf "%s\t%s\t%s\t%s\n", ENVIRON["HX_NAME"], p[3], p[4], text }' >> "$ALL"
done <<EOF
$(reg_list)
EOF

# Candidates, in first-seen order: explicit global, or seen in 2+ projects.
CAND="$(awk -F '\t' '
  { key = tolower($4); gsub(/[ \t]+/, " ", key); sub(/^ /, "", key); sub(/ $/, "", key)
    if (!(key in first)) { first[key] = NR; src[key] = $1; tag[key] = $3; txt[key] = $4; order[++n] = key }
    if (!((key, $1) in seen)) { seen[key, $1] = 1; projects[key]++ }
    if ($2 == "global") isglobal[key] = 1 }
  END { for (i = 1; i <= n; i++) { k = order[i]
          if (isglobal[k] || projects[k] >= 2)
            printf "%s\t%s\t%s\n", (projects[k] >= 2 ? "several" : src[k]), tag[k], txt[k] } }' "$ALL")"
rm -f "$ALL"

PROMOTED=0
if [ -n "$CAND" ]; then
  while IFS="$(printf '\t')" read -r src tag text; do
    [ -n "$text" ] || continue
    brain_has "$text" && continue
    PROMOTED=$(( PROMOTED + 1 ))
    if [ "$DRY" = "yes" ]; then echo "would promote: [$src] $text"; else echo "promoted $(brain_add "$src" "$tag" "$text"): $text"; fi
  done <<EOF
$CAND
EOF
fi

# Requirement catalog: every entry a project added with catalog.sh joins brain/catalog.md.
[ "$DRY" = "yes" ] || catalog_init
CATADDED=0
while IFS="$(printf "\t")" read -r name path version installed; do
  [ -n "$name" ] || continue
  dir="$(reg_resolve "$path")"
  is_ours "$dir" || continue
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    tag="$(printf "%s" "$l" | awk -F " [|] " "{ print \$4 }")"
    text="$(printf "%s" "$l" | sed -E "s/^- C[0-9]+ \\| [^|]* \\| [^|]* \\| [^|]* \\| //")"
    catalog_has "$text" && continue
    CATADDED=$(( CATADDED + 1 ))
    if [ "$DRY" = "yes" ]; then echo "would add to catalog: [$name] $text"; else echo "catalog $(catalog_add "$name" "$tag" "$text"): $text"; fi
  done <<EOC
$(catalog_lines "$dir/harness/memory/catalog.md" | grep "^- C")
EOC
done <<EOF
$(reg_list)
EOF
CSNAP="$BRAIN/.catalog.tmp"
catalog_snapshot > "$CSNAP"

# Global checks: only a line marked "global" in a project's harness/checks.tsv, the file its gates protect; never
# memory/check-proposals.md, which any session may edit.
check_log() { # <cause> <approved at> <project> <command>
  [ -f "$PROMOTED_CHECKS" ] || printf '# cause\tapproved at\tproject\tcommand (every check ever promoted; a line removed from package/harness/global-checks.tsv comes back only with a newer approval)\n' > "$PROMOTED_CHECKS"
  printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" >> "$PROMOTED_CHECKS"
}
CHKADDED=0; CHKNOTE=""
while IFS="$(printf '\t')" read -r name path version installed; do
  [ -n "$name" ] || continue
  dir="$(reg_resolve "$path")"
  is_ours "$dir" || continue
  # Only what is committed: a line a session has just written may still be refused by the gates of done.
  SAVED="$(git -C "$dir" show HEAD:./harness/checks.tsv 2>/dev/null | tr -d '\r' | awk -F '\t' '$1 !~ /^#/ && $1 != "" && $2 != "" && $4 == "global"')"
  while IFS= read -r l; do
    [ -n "$l" ] && ! printf '%s\n' "$SAVED" | grep -Fxq -- "$l" || continue
    cause="$(printf '%s' "$l" | cut -f 1)"; CHKNOTE="$CHKNOTE  - $cause ($name): approved for every project but harness/checks.tsv is not committed there; commit it, then sync again
"
  done <<EOC
$(check_lines "$dir/harness/checks.tsv" | awk -F '\t' '$4 == "global"')
EOC
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    cause="$(printf '%s' "$l" | cut -f 1)"; cmd="$(printf '%s' "$l" | cut -f 2)"; at="$(printf '%s' "$l" | cut -f 3)"
    # An approval not newer than the last one seen for the cause is an old one: it never brings back a retired check.
    last="$(check_lines "$PROMOTED_CHECKS" | awk -F '\t' -v c="$cause" '$1 == c && $2 "" > m "" { m = $2 } END { print m }')"
    isnew="yes"; [ -z "$last" ] || [[ "$at" > "$last" ]] || isnew="no"
    have="$(check_lines "$GCHECKS" | awk -F '\t' -v c="$cause" '$1 == c { print $2; exit }')"
    if [ -n "$have" ]; then
      if [ "$isnew" = "yes" ] && [ "$DRY" = "no" ]; then check_log "$cause" "$at" "$name" "$cmd"; fi
      [ "$have" = "$cmd" ] || CHKNOTE="$CHKNOTE  - $cause ($name): the global check of that cause has another command and is kept; $name runs its own
"; continue
    fi
    [ "$isnew" = "yes" ] || continue
    if ! printf '%s' "$cause" | grep -qE '^[a-z0-9]+(-[a-z0-9]+)*$'; then CHKNOTE="$CHKNOTE  - $name: '$cause' is not a kebab-case cause; not promoted
"; continue; fi
    if check_private "$cause $cmd"; then CHKNOTE="$CHKNOTE  - $cause ($name): its cause or command holds $REPLY; not promoted (approve one there that fits every project)
"; continue; fi
    case "$NEWCAUSES" in *" $cause "*) continue;; esac
    NEWCAUSES="$NEWCAUSES$cause "; CHKADDED=$(( CHKADDED + 1 ))
    if [ "$DRY" = "yes" ]; then echo "would promote check: $cause [$name]: $cmd"; continue; fi
    [ -f "$GCHECKS" ] || printf '# Global checks: cause<TAB>command<TAB>date\n' > "$GCHECKS"
    [ -z "$(tail -c 1 "$GCHECKS")" ] || printf '\n' >> "$GCHECKS"
    printf '%s\t%s\t%s\n' "$cause" "$cmd" "$(today)" >> "$GCHECKS"
    check_log "$cause" "$at" "$name" "$cmd"
    echo "promoted check $cause: $cmd"
  done <<EOC
$SAVED
EOC
done <<EOF
$(reg_list)
EOF

# Push the brain down to every project.
SNAP="$BRAIN/.global.tmp"
global_snapshot > "$SNAP"
PUSHED=0; HELD=""
while IFS="$(printf '\t')" read -r name path version installed; do
  [ -n "$name" ] || continue
  dir="$(reg_resolve "$path")"
  is_ours "$dir" || continue
  if { [ -n "$ONLY" ] && ! in_list "$name" "$ONLY"; } || in_list "$name" "$SKIP"; then HELD="$HELD $name"; continue; fi
  if [ "$IDLE" = "yes" ]; then busy_reason "$dir"; [ -z "$REPLY" ] || { HELD="$HELD $name"; continue; }; fi
  if ! same_file "$SNAP" "$dir/harness/memory/global.md"; then
    PUSHED=$(( PUSHED + 1 ))
    if [ "$DRY" = "yes" ]; then echo "would update: $name/harness/memory/global.md"
    else cp "$SNAP" "$dir/harness/memory/global.md"; fi
  fi
  if [ -f "$dir/harness/bin/catalog.sh" ] && ! same_file "$CSNAP" "$dir/harness/memory/catalog-global.md"; then
    if [ "$DRY" = "yes" ]; then echo "would update: $name/harness/memory/catalog-global.md"
    else cp "$CSNAP" "$dir/harness/memory/catalog-global.md"; fi
  fi
  # Global skills (brain/skills/<name>/...) are copied to harness/skills/global/<name>/.
  if [ -d "$BRAIN/skills" ]; then
    ( cd "$BRAIN/skills" && find . -type f | sed 's|^\./||' ) | while IFS= read -r rel; do
      [ -n "$rel" ] || continue
      if ! same_file "$BRAIN/skills/$rel" "$dir/harness/skills/global/$rel"; then
        if [ "$DRY" = "yes" ]; then echo "would copy skill file: $name/harness/skills/global/$rel"
        else mkdir -p "$(dirname "$dir/harness/skills/global/$rel")"; cp "$BRAIN/skills/$rel" "$dir/harness/skills/global/$rel"
             echo "copied skill file: $name/harness/skills/global/$rel"; fi
      fi
    done
  fi
  [ "$DRY" = "yes" ] || reg_set "$name" "$path" "$(tr -d '\r\n' < "$dir/harness/VERSION")"
done <<EOF
$(reg_list)
EOF
rm -f "$SNAP" "$CSNAP"

TOTAL="$(lesson_lines "$GLESSONS" | wc -l | tr -d ' ')"
echo "Sync: $PROJECTS project(s) read, $PROMOTED lesson(s) promoted, $PUSHED project(s) updated, $TOTAL global lesson(s) in the brain."
echo "Catalog: $CATADDED requirement(s) added, $(catalog_lines "$GCATALOG" | wc -l | tr -d " ") in brain/catalog.md."
echo "Checks: $CHKADDED promoted, $(check_lines "$GCHECKS" | wc -l | tr -d " ") global check(s) in package/harness/global-checks.tsv."
[ -z "$CHKNOTE" ] || printf 'Checks that need you:\n%s' "$CHKNOTE"
[ "$CHKADDED" -eq 0 ] || [ "$DRY" = "yes" ] || echo "Commit package/harness/global-checks.tsv here; sync-all brings it to the idle projects."
[ -z "$HELD" ] || echo "Only read (busy or left out):$HELD"
[ -n "$MISSING" ] && echo "Skipped (registered but no harness found):$MISSING"
[ "$DRY" = "yes" ] && echo "Dry run: nothing was changed."
[ "$DRY" = "yes" ] || { main_event sync "projects=$PROJECTS promoted=$PROMOTED pushed=$PUSHED"; write_index; }
exit 0
