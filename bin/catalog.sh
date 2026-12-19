#!/usr/bin/env bash
# bin/catalog.sh — the requirement catalog: what every new application should consider.
#   catalog.sh                          list brain/catalog.md
#   catalog.sh add [--tag AREA] "text"  add one directly (then run sync to share it)
# Projects add entries with harness/bin/catalog.sh add; sync collects them here and copies the
# catalog to every project, where a new project's Kickoff adopts or skips each one.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cmd="${1:-list}"; [ $# -gt 0 ] && shift
case "$cmd" in
  list)
    n="$(catalog_lines "$GCATALOG" | wc -l | tr -d ' ')"
    if [ "$n" -gt 0 ]; then catalog_lines "$GCATALOG"; else echo "(the catalog is empty)"; fi
    echo; echo "$n requirement(s) in brain/catalog.md." ;;
  add)
    tag="general"; text=""
    while [ $# -gt 0 ]; do
      case "$1" in --tag) tag="$(printf '%s' "${2:-general}" | tr -c 'A-Za-z0-9_-' '-')"; shift 2;; *) text="$1"; shift;; esac
    done
    text="$(printf '%s' "$text" | tr '\n\t\r' '   ' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//' -e 's/ | / \/ /g')"
    [ -n "$text" ] || die 'usage: catalog.sh add [--tag AREA] "requirement every new app should consider"'
    id="$(catalog_add "main" "$tag" "$text")"
    if [ -n "$id" ]; then main_event catalog_add "$id"; echo "Added $id. Run sync to copy it to every project."
    else echo "Already in the catalog; nothing added."; fi ;;
  *) die "unknown command '$cmd' (list | add)";;
esac
