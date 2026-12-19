#!/usr/bin/env bash
# bin/report.sh — what was done, across every registered project, in a date range.
# Built only from recorded facts (history, events, git log); nothing is summarised by an AI.
#   report.sh --yesterday | --today | --days N
#   report.sh --from 2026-12-08 --to 2026-12-10
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

days_ago() { date -d "$1 days ago" +%Y-%m-%d 2>/dev/null || date -v-"$1"d +%Y-%m-%d; }

FROM=""; TO=""
while [ $# -gt 0 ]; do
  case "$1" in
    --today) FROM="$(today)"; TO="$FROM"; shift;;
    --yesterday) FROM="$(days_ago 1)"; TO="$FROM"; shift;;
    --days) FROM="$(days_ago "${2:-7}")"; TO="$(today)"; shift 2;;
    --from) FROM="${2:-}"; shift 2;;
    --to) TO="${2:-}"; shift 2;;
    *) die "unknown option $1 (--today | --yesterday | --days N | --from DATE --to DATE)";;
  esac
done
[ -n "$FROM" ] || FROM="$(today)"
[ -n "$TO" ] || TO="$(today)"
printf '%s%s' "$FROM" "$TO" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}[0-9]{4}-[0-9]{2}-[0-9]{2}$' || die "dates must be YYYY-MM-DD"

echo "Activity from $FROM to $TO"
reg_init
while IFS="$(printf '\t')" read -r name path version installed; do
  [ -n "$name" ] || continue
  dir="$(reg_resolve "$path")"
  echo
  echo "== $name =="
  if ! is_ours "$dir"; then echo "(no harness found at $path)"; continue; fi

  h="$(tr -d '\r' < "$dir/harness/progress/history.md" 2>/dev/null \
        | awk -v f="$FROM" -v t="$TO" '/^- [0-9][0-9][0-9][0-9]-/ { d = substr($0, 3, 10); if (d >= f && d <= t) print }')"
  echo "Features finished or rolled back:"
  if [ -n "$h" ]; then printf '%s\n' "$h" | sed 's/^/  /'; else echo "  (none)"; fi

  l="$(lesson_lines "$dir/harness/memory/lessons.md" \
        | awk -F ' [|] ' -v f="$FROM" -v t="$TO" '$2 >= f && $2 <= t')"
  echo "Lessons recorded:"
  if [ -n "$l" ]; then printf '%s\n' "$l" | sed 's/^/  /'; else echo "  (none)"; fi

  e="$(tr -d '\r' < "$dir/harness/progress/events.log" 2>/dev/null \
        | awk -F '\t' -v f="$FROM" -v t="$TO" '{ d = substr($1, 1, 10) } d >= f && d <= t && $2 ~ /^(feature_|init_fail|stop_|hook_denied)/')"
  echo "Events (UTC; this machine only, the log is not committed):"
  if [ -n "$e" ]; then printf '%s\n' "$e" | sed 's/^/  /'; else echo "  (none)"; fi

  if git -C "$dir" rev-parse --verify -q HEAD >/dev/null 2>&1; then
    g="$(git -C "$dir" log --since="$FROM 00:00:00" --until="$TO 23:59:59" --date=short --pretty='%h %ad %an: %s' 2>/dev/null)"
    echo "Commits:"
    if [ -n "$g" ]; then printf '%s\n' "$g" | sed 's/^/  /'; else echo "  (none)"; fi
  fi
done <<EOF
$(reg_list)
EOF
