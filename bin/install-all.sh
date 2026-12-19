#!/usr/bin/env bash
# bin/install-all.sh — install or upgrade the harness in every git project inside a folder.
#   install-all.sh <folder>                    show the plan for every project (changes nothing)
#   install-all.sh <folder> --yes              apply it
#   install-all.sh <folder> --yes --only "ProjectA,ProjectB"
#   install-all.sh <folder> --yes --skip "ProjectC,Old stuff"
#   install-all.sh <folder> --yes --hooks claude,codex
#   install-all.sh <folder> --yes --only "ProjectA" --profile NAME   (a profile for these projects)
#
# Without --yes it only shows the plan: "plan first" is built in.
# It acts only on sub-folders that are git repositories at their own root and have no
# uncommitted changes. Everything else is listed as skipped, with the reason, and left alone.
# Each project gets its own independent harness/ folder; nothing is written in <folder> itself.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

P=""; YES="no"; ONLY=""; SKIP=""; HOOKS=""; PROFILE_ARG=""
while [ $# -gt 0 ]; do
  case "$1" in
    --yes) YES="yes"; shift;;
    --dry-run) YES="no"; shift;;
    --only) [ $# -ge 2 ] || die "--only needs a value"; ONLY="${2:-}"; shift 2;;
    --skip) [ $# -ge 2 ] || die "--skip needs a value"; SKIP="${2:-}"; shift 2;;
    --hooks) [ $# -ge 2 ] || die "--hooks needs a value"; HOOKS="${2:-}"; shift 2;;
    --profile)
      profile_ok "${2:-}" || die "unknown profile '${2:-}'. Available: $(profile_names). Nothing changed."
      PROFILE_ARG="$2"; shift 2;;
    -h|--help) sed -n '2,13p' "${BASH_SOURCE[0]}"; exit 0;;
    -*) die "unknown option $1";;
    *) P="$1"; shift;;
  esac
done
[ -n "$P" ] && [ -d "$P" ] || die "usage: install-all.sh <folder that contains projects> [--yes] [--only LIST] [--skip LIST]"
P="$(abs_dir "$P")"

in_list() { # <name> <comma list>
  case ",$2," in *",$1,"*) return 0;; esac
  return 1
}

BIN="$(dirname "${BASH_SOURCE[0]}")"
DONE=""; LEFT=""
for d in "$P"/*/; do
  [ -d "$d" ] || continue
  d="$(abs_dir "$d")"; name="$(basename "$d")"
  [ "$d" = "$MAIN_DIR" ] && continue
  if [ -n "$ONLY" ] && ! in_list "$name" "$ONLY"; then LEFT="$LEFT  - $name: not in --only
"; continue; fi
  if in_list "$name" "$SKIP"; then LEFT="$LEFT  - $name: in --skip
"; continue; fi
  if is_main "$d"; then LEFT="$LEFT  - $name: a Main Orchestrator, not a project (upgrade it with install-main)
"; continue; fi
  if [ -f "$d/harness/bin/install-all.sh" ]; then LEFT="$LEFT  - $name: holds a main harness (a folder of projects, not a project)
"; continue; fi
  if [ -e "$d/harness" ] && ! is_ours "$d"; then LEFT="$LEFT  - $name: has a harness/ folder that is not ours
"; continue; fi
  top="$(git -C "$d" rev-parse --show-toplevel 2>/dev/null)" || top=""
  if [ -z "$top" ] || [ "$(abs_dir "$top")" != "$d" ]; then LEFT="$LEFT  - $name: not a git repository at its own root (install it alone if it is a project)
"; continue; fi
  if [ -n "$(git -C "$d" status --porcelain -- . ":(exclude)harness" 2>/dev/null)" ]; then LEFT="$LEFT  - $name: uncommitted changes (commit or stash, then run again)
"; continue; fi

  m="$(active_in "$d")"
  if [ -n "$m" ]; then LEFT="$LEFT  - $name: an AI session used the harness $m minute(s) ago (stop it, then run again)
"; continue; fi

  echo "=================================================================="
  set -- "$d"
  [ -n "$HOOKS" ] && set -- "$@" --hooks "$HOOKS"
  [ -n "$PROFILE_ARG" ] && set -- "$@" --profile "$PROFILE_ARG"
  if [ "$YES" = "yes" ]; then set -- "$@" --yes; else set -- "$@" --dry-run; fi
  if bash "$BIN/install.sh" "$@"; then DONE="$DONE  - $name
"; else LEFT="$LEFT  - $name: the installer stopped (see its message above)
"; fi
done

echo "=================================================================="
if [ "$YES" = "yes" ]; then echo "Installed or already up to date:"; else echo "Would be installed or upgraded (plan shown above):"; fi
printf '%s' "${DONE:-  (none)
}"
echo "Left alone:"
printf '%s' "${LEFT:-  (none)
}"
if [ "$YES" = "yes" ]; then
  write_index
  echo "Project index written: $BRAIN/INDEX.md"
  echo "Next: review and commit in each project; confirm each detected TEST_COMMAND."
else
  echo "Nothing was changed. To apply: run again with --yes (add --only or --skip to choose projects)."
fi
