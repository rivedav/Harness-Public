#!/usr/bin/env bash
# bin/uninstall.sh — remove the harness from one project.
#   uninstall.sh <project-dir> [--dry-run] [--yes] [--force-active]
# Removes harness/, the marked blocks in AGENTS.md and CLAUDE.md, and hook settings files that
# are still exactly what the installer wrote. The project's lessons are first saved in the main
# brain (brain/archive/), so nothing learned is lost.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

T=""; YES="no"; DRY="no"; ACTIVE_OK="no"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY="yes"; shift;;
    --yes) YES="yes"; shift;;
    --force-active) ACTIVE_OK="yes"; shift;;
    -*) die "unknown option $1";;
    *) T="$1"; shift;;
  esac
done
[ -n "$T" ] && [ -d "$T" ] || die "usage: uninstall.sh <project-dir> [--dry-run] [--yes]"
T="$(abs_dir "$T")"; H="$T/harness"; NAME="$(basename "$T")"
is_ours "$T" || die "no harness installed by this tool in $T. Nothing changed."
m="$(active_in "$T")"
if [ -n "$m" ] && [ "$ACTIVE_OK" != "yes" ]; then
  die "an AI session used the harness in $T $m minute(s) ago. Stop that session first, or pass --force-active. Nothing changed."
fi

# A throwaway project in a temporary folder that this main harness never registered (install.sh
# skips those): leave the brain alone, no archive, no registry or index change.
NOREG=""
if [ "${HX_REGISTER_TEMP:-}" != "1" ] && in_temp "$T" && ! in_temp "$MAIN_DIR" \
   && ! reg_list | awk -F '\t' -v p="$(reg_path_for "$T")" '$2 == p { f = 1 } END { exit !f }'; then
  NOREG="yes"
fi
echo "Uninstall harness from $T"
echo "Plan:"
if [ -n "$NOREG" ]; then echo "  keep    the main brain as it is ($T is a throwaway project in a temporary folder, never registered)"
else echo "  save    harness/memory/lessons.md to the main brain archive"; fi
echo "  delete  harness/ (features, progress and docs inside it go with it; git history keeps them if committed)"
has_block "$T/AGENTS.md" && echo "  remove  harness block from AGENTS.md"
has_block "$T/CLAUDE.md" && echo "  remove  harness block from CLAUDE.md"
same_file "$PKG/harness/hooks/claude.settings.json" "$T/.claude/settings.json" && echo "  delete  .claude/settings.json (unchanged since install)"
same_file "$PKG/harness/hooks/codex.hooks.json" "$T/.codex/hooks.json" && echo "  delete  .codex/hooks.json (unchanged since install)"

if [ "$DRY" = "yes" ]; then echo "Dry run: nothing was changed."; exit 0; fi
if [ "$YES" != "yes" ]; then
  if [ -t 0 ]; then
    printf 'Apply this plan? [y/N] '; read -r answer
    case "$answer" in y|Y|yes|YES) ;; *) echo "Cancelled; nothing was changed."; exit 3;; esac
  else
    echo "Not applied. Review the plan, then re-run with --yes."; exit 3
  fi
fi

if [ -z "$NOREG" ] && [ -n "$(lesson_lines "$H/memory/lessons.md")" ]; then
  mkdir -p "$BRAIN/archive"
  cp "$H/memory/lessons.md" "$BRAIN/archive/$NAME-lessons-$(today).md"
fi
if [ -z "$NOREG" ] && [ -n "$(catalog_lines "$H/memory/catalog.md")" ]; then
  mkdir -p "$BRAIN/archive"
  cp "$H/memory/catalog.md" "$BRAIN/archive/$NAME-catalog-$(today).md"
fi

remove_block "$T/AGENTS.md" append
remove_block "$T/CLAUDE.md" prepend
if same_file "$PKG/harness/hooks/claude.settings.json" "$T/.claude/settings.json"; then
  rm -f "$T/.claude/settings.json"; rmdir "$T/.claude" 2>/dev/null || true
fi
if same_file "$PKG/harness/hooks/codex.hooks.json" "$T/.codex/hooks.json"; then
  rm -f "$T/.codex/hooks.json"; rmdir "$T/.codex" 2>/dev/null || true
fi

# Only ever delete a folder literally named "harness" that carries our VERSION file.
case "$H" in */harness) [ -f "$H/VERSION" ] && rm -rf "$H";; esac

if [ -z "$NOREG" ]; then reg_remove "$(reg_path_for "$T")"
  main_event uninstall "$NAME"
  write_index; fi
echo "Removed. If hook entries were merged by hand into an existing settings file, remove them by hand."
