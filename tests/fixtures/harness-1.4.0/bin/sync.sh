#!/usr/bin/env bash
# bin/sync.sh — the learning loop between projects and the main brain. No AI judgement involved.
#   sync.sh [--dry-run]
# 1. Pull:    read harness/memory/lessons.md in every registered project.
# 2. Promote: a lesson joins the main brain (brain/lessons.md) when
#               - it was recorded with --global, or
#               - the same lesson text was recorded in two or more projects.
# 3. Catalog: every requirement a project added with catalog.sh joins brain/catalog.md.
# 4. Push:    write the brain's lessons to harness/memory/global.md and the catalog to
#             harness/memory/catalog-global.md in every project,
#             where init.sh shows them at the start of each session.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DRY="no"; [ "${1:-}" = "--dry-run" ] && DRY="yes"
reg_init; brain_init

ALL="$BRAIN/.sync.tmp"; : > "$ALL"
PROJECTS=0; MISSING=""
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

# Push the brain down to every project.
SNAP="$BRAIN/.global.tmp"
global_snapshot > "$SNAP"
PUSHED=0
while IFS="$(printf '\t')" read -r name path version installed; do
  [ -n "$name" ] || continue
  dir="$(reg_resolve "$path")"
  is_ours "$dir" || continue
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
[ -n "$MISSING" ] && echo "Skipped (registered but no harness found):$MISSING"
[ "$DRY" = "yes" ] && echo "Dry run: nothing was changed."
[ "$DRY" = "yes" ] || { main_event sync "projects=$PROJECTS promoted=$PROMOTED pushed=$PUSHED"; write_index; }
exit 0
