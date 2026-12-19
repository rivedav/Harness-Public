#!/usr/bin/env bash
# bin/status.sh — one line per registered project. Read-only.
#   status.sh [--json]   (--json: one object for a dashboard; see docs/DASHBOARD.md)
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
reg_init

if [ "${1:-}" = "--json" ]; then
  # For a dashboard: every project's own status.sh --json, wrapped in one object.
  printf '{\n  "generated": "%s",\n  "package_version": %s,\n  "global_lessons": %s,\n  "catalog": %s,\n  "projects": [\n' "$(now)" "$(json_str "$(pkg_version)")" \
    "$(lesson_lines "$GLESSONS" | wc -l | tr -d ' ')" "$(catalog_lines "$GCATALOG" | wc -l | tr -d ' ')"
  first=1
  while IFS="$(printf '\t')" read -r name path version installed; do
    [ -n "$name" ] || continue
    dir="$(reg_resolve "$path")"
    [ $first -eq 1 ] || printf ',\n'; first=0
    printf '    {"name": %s, "registered_path": %s, "upgrade_available": %s, "status": ' "$(json_str "$name")" "$(json_str "$path")" "$([ -f "$dir/harness/VERSION" ] && [ "$(tr -d '\r\n' < "$dir/harness/VERSION")" != "$(pkg_version)" ] && json_str "$(pkg_version)" || echo null)"
    # < /dev/null: a script that runs in WSL would read the rest of the project list from this loop.
    if [ -f "$dir/harness/bin/status.sh" ]; then bash "$dir/harness/bin/status.sh" --json < /dev/null | sed '1!s/^/    /' | sed -e '$s/$/}/'
    elif is_ours "$dir"; then printf 'null, "note": "harness %s; upgrade for status"}' "$(tr -d '\r\n' < "$dir/harness/VERSION")"
    else printf 'null, "note": "no harness found"}'; fi
  done <<EOF
$(reg_list)
EOF
  printf '\n  ]\n}\n'
  exit 0
fi

PV="$(pkg_version)"
printf '%-22s %-8s %-8s %-4s %-5s %-5s %-8s %s\n' PROJECT VERSION PENDING WIP DONE RED LESSONS TEST_COMMAND
COUNT=0
while IFS="$(printf '\t')" read -r name path version installed; do
  [ -n "$name" ] || continue
  COUNT=$(( COUNT + 1 ))
  dir="$(reg_resolve "$path")"
  if ! is_ours "$dir"; then
    printf '%-22s %s\n' "$name" "(no harness found at $path)"
    continue
  fi
  # A sub-shell per project so one project's config cannot leak into the next.
  (
    HX_WSL=0   # read it here: a 1.7.0+ lib.sh would otherwise re-run this script in WSL
    . "$dir/harness/bin/lib.sh"
    v="$(tr -d '\r\n' < "$dir/harness/VERSION")"; [ "$v" = "$PV" ] || v="$v*"
    printf '%-22s %-8s %-8s %-4s %-5s %-5s %-8s %s\n' "$name" \
      "$v" \
      "$(count_status pending)" "$(count_status in_progress)" "$(count_status done)" \
      "$KNOWN_RED" "$(lesson_lines "$LESSONS" | wc -l | tr -d ' ')" "${TEST_COMMAND:-(not set)}"
  )
done <<EOF
$(reg_list)
EOF
echo
echo "$COUNT project(s) registered. Package version: $(pkg_version). * = older than the package: ask \"Upgrade the harness in <project>\". Global lessons: $(lesson_lines "$GLESSONS" | wc -l | tr -d ' ')."
