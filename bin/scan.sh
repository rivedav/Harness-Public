#!/usr/bin/env bash
# bin/scan.sh — look at every project folder inside a folder. Read-only; changes nothing.
#   scan.sh <folder>
# Prints one line per sub-folder: whether it is a git project, whether the harness is
# installed, and what install-all would do with it.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

P="${1:-}"
[ -n "$P" ] && [ -d "$P" ] || die "usage: scan.sh <folder that contains projects>"
P="$(abs_dir "$P")"
VERSION="$(pkg_version)"

# scan_one <dir> -> "action<TAB>detail" ; action is install | upgrade | current | skip | blocked
scan_one() {
  local d="$1" top
  if [ "$d" = "$MAIN_DIR" ]; then echo "skip	this is the main harness"; return; fi
  if is_main "$d"; then echo "skip	a Main Orchestrator, not a project (upgrade it with install-main)"; return; fi
  if [ -f "$d/harness/bin/install-all.sh" ]; then echo "skip	holds a main harness; it is a folder of projects, scan it instead"; return; fi
  if [ -e "$d/harness" ] && ! is_ours "$d"; then echo "skip	has a harness/ folder that is not ours"; return; fi
  if ! top="$(git -C "$d" rev-parse --show-toplevel 2>/dev/null)" || [ "$(abs_dir "$top")" != "$d" ]; then
    if [ -z "$(ls -A "$d" 2>/dev/null)" ]; then echo "skip	empty folder (install it alone with --git-init for a new project)"
    else echo "skip	not a git repository (install it alone if it is a project)"; fi
    return
  fi
  if [ -n "$(git -C "$d" status --porcelain -- . ":(exclude)harness" 2>/dev/null)" ]; then echo "blocked	uncommitted changes; commit or stash first"; return; fi
  m="$(active_in "$d")"; if [ -n "$m" ]; then echo "blocked	an AI session used the harness $m min ago; stop it first"; return; fi
  if is_ours "$d"; then
    if [ "$(tr -d '\r\n' < "$d/harness/VERSION")" = "$VERSION" ]; then echo "current	harness $VERSION installed"
    else echo "upgrade	harness $(tr -d '\r\n' < "$d/harness/VERSION") -> $VERSION"; fi
    return
  fi
  echo "install	new install"
}

echo "Scan of $P   (package version $VERSION)"
printf '%-24s %-9s %-10s %-10s %-9s %-16s %s\n' PROJECT ACTION AGENTS.md CLAUDE.md STACK TEST_COMMAND NOTE
N=0
for d in "$P"/*/; do
  [ -d "$d" ] || continue
  d="$(abs_dir "$d")"
  N=$(( N + 1 ))
  IFS="$(printf '\t')" read -r action detail <<EOF
$(scan_one "$d")
EOF
  a="no"; [ -f "$d/AGENTS.md" ] && a="yes"
  c="no"; [ -f "$d/CLAUDE.md" ] && c="yes"
  if is_ours "$d"; then t="$(tr -d '\r' < "$d/harness/config.sh" | sed -nE 's/^TEST_COMMAND="([^"]*)".*/\1/p' | head -n 1)"; else t="$(detect_test_cmd "$d")"; fi
  printf '%-24s %-9s %-10s %-10s %-9s %-16s %s\n' "$(basename "$d")" "$action" "$a" "$c" "$(detect_stack "$d")" "${t:--}" "$detail"
done
echo
echo "$N folder(s). install/upgrade = install-all would act on it; skip/blocked = it would not."
echo "A project with CLAUDE.md = yes gets one block inserted at the top of that file; check it has no rule against that."
