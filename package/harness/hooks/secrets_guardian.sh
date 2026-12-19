#!/usr/bin/env bash
# harness/hooks/secrets_guardian.sh — PreToolUse hook for Claude Code and Codex.
# Blocks reading or editing real .env files and dangerous recursive deletions.
#   allow: exit 0      block: exit 2 with the reason on stderr
# It reads the JSON on stdin with sed, not a JSON parser. It is a guardrail
# against mistakes, not a security boundary.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/../bin/lib.sh";; *) . ../bin/lib.sh;; esac   # first: it may move this hook to WSL (1.7.0)
payload="$(cat 2>/dev/null | tr '\n\r' '  ' || true)"

deny() { echo "Blocked by harness: $1" >&2; log_event hook_denied "$1"; exit 2; }

# field <name> — value of the last "name": "..." string in the payload.
field() {
  printf '%s' "$payload" | sed -nE 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"((\\.|[^"\\])*)".*/\1/p'
}

is_real_env() { # <file name>
  case "$1" in
    .env|.env.*)
      case "$1" in *.example|*.sample|*.template|*.dist) return 1;; *) return 0;; esac;;
  esac
  return 1
}

# 1. File tools: file_path / path
path="$(field file_path)"; [ -n "$path" ] || path="$(field path)"
if [ -n "$path" ]; then
  name="$(printf '%s' "$path" | tr '\\' '/' | sed -E 's|.*/||')"
  is_real_env "$name" && deny "do not read or edit real .env files ($name). Use .env.example."
fi

# 2. Shell tools: command
cmd="$(field command)"
if [ -n "$cmd" ]; then
  # 2a. any .env file named in the command
  for tok in $(printf '%s' "$cmd" | grep -oE '(^|[^A-Za-z0-9_.-])\.env(\.[A-Za-z0-9_-]+)*' | sed -E 's/^[^.]*//'); do
    is_real_env "$tok" && deny "the command touches a real .env file ($tok). Use .env.example."
  done

  # 2b. recursive deletions
  if printf '%s' "$cmd" | grep -qE '(^|[;&|(]|[[:space:]])rm[[:space:]]+(-[A-Za-z]*[rR][A-Za-z]*|--recursive)'; then
    # Allowed only when every target is a build or cache folder from SAFE_DELETE_DIRS.
    targets="$(printf '%s' "$cmd" | sed -E 's/^.*(^|[;&|(]|[[:space:]])rm[[:space:]]+//' | sed -E 's/[;&|)].*$//')"
    safe="yes"; seen="no"
    for t in $targets; do
      case "$t" in -*) continue;; esac
      seen="yes"
      t="$(printf '%s' "$t" | tr -d "\"'" | tr '\\' '/' | sed -E 's|/+$||')"
      case "$t" in /*|~*|*..*|*\**|*\$*|[A-Za-z]:*|"") safe="no";; esac
      base="${t##*/}"
      case " $SAFE_DELETE_DIRS " in *" $base "*) ;; *) safe="no";; esac
    done
    [ "$safe" = "yes" ] && [ "$seen" = "yes" ] || deny "recursive deletion outside build/cache folders. Ask the user to run it."
  fi
  printf '%s' "$cmd" | grep -qE 'git[[:space:]]+clean[[:space:]]+-[A-Za-z]*[dfx]' && deny "git clean deletes untracked files. Ask the user to run it."
  printf '%s' "$cmd" | grep -qE 'find[[:space:]].*-delete' && deny "find -delete. Ask the user to run it."
  printf '%s' "$cmd" | grep -qiE 'Remove-Item[[:space:]].*-Recurse|(^|[[:space:]])(rd|rmdir)[[:space:]]+/s' && deny "recursive deletion. Ask the user to run it."
fi

exit 0
