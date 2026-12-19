#!/usr/bin/env bash
# bin/skills.sh — every skill in one list: the brain's global skills and each project's own.
#   skills.sh [--json]
# A skill is a folder with a SKILL.md; its name and description come from the front matter
# (name: / description:) or, failing that, the folder name and first heading.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
reg_init
JSON="no"; [ "${1:-}" = "--json" ] && JSON="yes"

fm() { # <SKILL.md> <key>
  tr -d '\r' < "$1" | awk -v k="$2" 'NR == 1 && $0 == "---" { f = 1; next } f && $0 == "---" { exit } f && index($0, k ":") == 1 { sub("^" k ":[ ]*", ""); print; exit }'
}
emit() { # <scope> <project> <SKILL.md path>
  local name desc dir
  dir="$(dirname "$3")"
  name="$(fm "$3" name)"; [ -n "$name" ] || name="$(basename "$dir")"
  desc="$(fm "$3" description)"; [ -n "$desc" ] || desc="$(tr -d '\r' < "$3" | grep -m 1 '^# ' | sed 's/^# //')"
  printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$name" "$desc" "$3"
}

TMP="$BRAIN/.skills.$$.tmp"
{
  [ -d "$BRAIN/skills" ] && find "$BRAIN/skills" -name SKILL.md -type f | sort | while IFS= read -r f; do emit global "-" "$f"; done
  while IFS="$(printf '\t')" read -r name path version installed; do
    [ -n "$name" ] || continue
    dir="$(reg_resolve "$path")"
    [ -d "$dir/harness/skills" ] || continue
    # Project skills only; harness/skills/global/ holds copies of the brain's skills.
    find "$dir/harness/skills" -path "$dir/harness/skills/global" -prune -o -name SKILL.md -type f -print | sort \
      | while IFS= read -r f; do emit project "$name" "$f"; done
  done <<REG
$(reg_list)
REG
} > "$TMP"

if [ "$JSON" = "yes" ]; then
  printf '{"skills": [\n'
  first=1
  while IFS="$(printf '\t')" read -r scope proj name desc path; do
    [ $first -eq 1 ] || printf ',\n'; first=0
    if [ "$proj" = "-" ]; then pj=null; else pj="$(json_str "$proj")"; fi
    printf '  {"scope": "%s", "project": %s, "name": %s, "description": %s, "path": %s}' "$scope" \
      "$pj" "$(json_str "$name")" "$(json_str "$desc")" "$(json_str "$path")"
  done < "$TMP"
  printf '\n]}\n'
else
  printf '%-8s %-20s %-24s %s\n' SCOPE PROJECT SKILL DESCRIPTION
  while IFS="$(printf '\t')" read -r scope proj name desc path; do
    printf '%-8s %-20s %-24s %s\n' "$scope" "$proj" "$name" "$desc"
  done < "$TMP"
  [ -s "$TMP" ] || echo "(no skills yet: add brain/skills/<name>/SKILL.md, or harness/skills/<name>/SKILL.md in a project)"
fi
rm -f "$TMP"
