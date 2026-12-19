#!/usr/bin/env bash
# harness/bin/catalog.sh — reusable requirements: what every new application should consider.
#   catalog.sh                          list this project's entries and the global catalog
#   catalog.sh add [--tag AREA] "text"  record a requirement other apps should consider
#   catalog.sh pending                  global entries not yet adopted or skipped here
#   catalog.sh decide <R-id> adopt|skip "why"   record the decision in memory/decisions.md
#
# Entries added here go to memory/catalog.md. The main harness "sync" collects them into its
# brain/catalog.md and copies that catalog to memory/catalog-global.md in every project, where
# the Kickoff of a new project goes through it.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)
die() { echo "catalog.sh: $1" >&2; exit 1; }
DEC="$HARNESS_DIR/memory/decisions.md"

decided_ids() { [ -f "$DEC" ] && tr -d '\r' < "$DEC" | sed -nE 's/^- [0-9-]+ catalog (R[0-9]+) (adopt|skip):.*/\1/p' | sort -u; }
pending_lines() {
  local d; d="$(decided_ids)"
  catalog_lines "$GCATALOG" | while IFS= read -r l; do
    id="$(printf '%s' "$l" | sed -E 's/^- (R[0-9]+) .*/\1/')"
    printf '%s\n' "$d" | grep -qx "$id" || printf '%s\n' "$l"
  done
}

cmd="${1:-list}"; [ $# -gt 0 ] && shift
case "$cmd" in
  list)
    echo "-- This project's entries (harness/memory/catalog.md) --"
    n="$(catalog_lines "$CATALOG" | wc -l | tr -d ' ')"
    if [ "$n" -gt 0 ]; then catalog_lines "$CATALOG"; else echo "(none)"; fi
    echo
    echo "-- Global catalog from the main harness (harness/memory/catalog-global.md) --"
    n="$(catalog_lines "$GCATALOG" | wc -l | tr -d ' ')"
    if [ "$n" -gt 0 ]; then catalog_lines "$GCATALOG"; else echo "(none yet)"; fi
    ;;
  pending)
    p="$(pending_lines)"
    if [ -n "$p" ]; then printf '%s\n' "$p"; else echo "(none: every global entry is adopted or skipped)"; fi
    ;;
  add)
    state_lock
    tag="general"; text=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --tag) tag="$(printf '%s' "${2:-general}" | tr -c 'A-Za-z0-9_-' '-')"; shift 2;;
        *) text="$1"; shift;;
      esac
    done
    text="$(printf '%s' "$text" | tr '\n\t\r' '   ' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//' -e 's/ | / \/ /g')"
    [ -n "$text" ] || die 'usage: catalog.sh add [--tag AREA] "requirement every new app should consider"'
    want="$(norm "$text")"
    if { catalog_lines "$CATALOG"; catalog_lines "$GCATALOG"; } | sed -E 's/^- [CR][0-9]+ \| [^|]* \| [^|]* \| [^|]* \| //' \
         | tr '[:upper:]' '[:lower:]' | tr -s ' ' | grep -Fxq -- "$want"; then
      echo "Already in the catalog; nothing added."; exit 0
    fi
    [ -f "$CATALOG" ] || printf '# Requirement catalog (this project)\n\nRequirements found here that every new application should consider.\nWritten by `catalog.sh add`; collected by the main harness `sync`.\n\n' > "$CATALOG"
    max="$(catalog_lines "$CATALOG" | sed -E 's/^- C0*([0-9]+) .*$/\1/' | sort -n | tail -n 1)"
    id="$(printf 'C%04d' $(( ${max:-0} + 1 )))"
    printf -- '- %s | %s | %s | %s | %s\n' "$id" "$(today)" "$(basename "$PROJECT_DIR")" "$tag" "$text" >> "$CATALOG"
    log_event catalog_add "$id $text"
    echo "Recorded $id. The main harness sync shares it with every project."
    ;;
  decide)
    state_lock
    id="${1:-}"; what="${2:-}"; why="${3:-}"
    [ -n "$id" ] && [ -n "$why" ] && { [ "$what" = "adopt" ] || [ "$what" = "skip" ]; } \
      || die 'usage: catalog.sh decide <R-id> adopt|skip "why"'
    l="$(catalog_lines "$GCATALOG" | grep -E "^- $id \\| " | head -n 1)"
    [ -n "$l" ] || die "no global catalog entry $id"
    text="$(printf '%s' "$l" | sed -E 's/^- R[0-9]+ \| [^|]* \| [^|]* \| [^|]* \| //')"
    [ -f "$DEC" ] || printf '# Decisions\n\n' > "$DEC"
    printf -- '- %s catalog %s %s: %s — %s\n' "$(today)" "$id" "$what" "$text" "$(printf '%s' "$why" | tr '\n\r' '  ')" >> "$DEC"
    log_event catalog_decide "$id $what"
    echo "Recorded: $id $what."
    [ "$what" = "adopt" ] && echo "Add it as a feature: bash harness/bin/feature.sh add \"$text\" \"criterion\""
    ;;
  *) die "unknown command '$cmd' (list | add | pending | decide)";;
esac
exit 0
