#!/usr/bin/env bash
# bin/install.sh — install or upgrade the harness in one project. Safe to run again.
#
#   install.sh <project-dir> [options]
#     --dry-run          show the plan, change nothing
#     --yes              apply without asking (use after reviewing a --dry-run)
#     --test-cmd "CMD"   set TEST_COMMAND (otherwise detected on first install)
#     --known-red        accept that the project's tests already fail (sets KNOWN_RED="yes")
#     --git-init         run "git init" when the folder is not a git repository
#     --hooks LIST       also install hook settings: claude, codex or claude,codex
#     --allow-dirty      proceed although git has uncommitted changes
#     --allow-nested     proceed although the folder is inside a larger git repository
#     --force-active     proceed although an AI session used the harness there in the last minutes
#
# It writes only: <project>/harness/, one marked block in AGENTS.md, one marked block in
# CLAUDE.md, and (with --hooks) a settings file that does not exist yet. Project state and
# settings are never touched; seeded roles, skills and doc templates are refreshed only while
# untouched (checksums in harness/.seeded); index tables only gain missing rows.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

T=""; YES="no"; DRY="no"; TESTCMD=""; TESTCMD_SET="no"; KNOWNRED="no"
GITINIT="no"; DIRTY_OK="no"; NESTED_OK="no"; HOOKS=""; ACTIVE_OK="no"
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY="yes"; shift;;
    --yes) YES="yes"; shift;;
    --test-cmd) TESTCMD="${2:-}"; TESTCMD_SET="yes"; shift 2;;
    --known-red) KNOWNRED="yes"; shift;;
    --git-init) GITINIT="yes"; shift;;
    --hooks) HOOKS="${2:-}"; shift 2;;
    --allow-dirty) DIRTY_OK="yes"; shift;;
    --allow-nested) NESTED_OK="yes"; shift;;
    --force-active) ACTIVE_OK="yes"; shift;;
    -h|--help) sed -n '2,18p' "${BASH_SOURCE[0]}"; exit 0;;
    -*) die "unknown option $1";;
    *) [ -z "$T" ] || die "one project at a time"; T="$1"; shift;;
  esac
done
[ -n "$T" ] || die "usage: install.sh <project-dir> [--dry-run] [--yes] ... (see --help)"
[ -d "$T" ] || die "not a folder: $T"
T="$(abs_dir "$T")"
[ "$T" = "$MAIN_DIR" ] && die "that is the main harness folder itself, not a project"
case "$T/" in "$MAIN_DIR"/bin/*|"$MAIN_DIR"/package/*|"$MAIN_DIR"/brain/*|"$MAIN_DIR"/docs/*) die "that folder is part of the main harness, not a project";; esac
[ "$T" = "$(dirname "$MAIN_DIR")" ] && die "that is the parent folder of all projects. Install into one project folder at a time."
# A folder that holds other projects is a parent, not a project.
if [ "$NESTED_OK" != "yes" ]; then
  for child in "$T"/*/; do
    [ -e "${child}.git" ] || [ -f "${child}harness/VERSION" ] || continue
    die "$T contains other projects ($(basename "$child") is a git repository or has a harness). Install into one project folder at a time, or pass --allow-nested if this really is a single project."
  done
fi
H="$T/harness"
NAME="$(basename "$T")"
VERSION="$(pkg_version)"

# ---- preflight (read-only) ----
WARNINGS=""
warn() { WARNINGS="$WARNINGS  ! $1
"; }

INGIT="no"; DO_GITINIT="no"
if top="$(git -C "$T" rev-parse --show-toplevel 2>/dev/null)"; then
  INGIT="yes"
  if [ "$(abs_dir "$top")" != "$T" ]; then
    [ "$NESTED_OK" = "yes" ] || die "$T is inside the git repository $top. Install at the repository root, or pass --allow-nested."
    warn "installing inside a larger git repository ($top)"
  fi
  if [ -n "$(git -C "$T" status --porcelain -- . ":(exclude)harness" 2>/dev/null)" ] && [ "$DIRTY_OK" != "yes" ]; then
    if [ "$DRY" = "yes" ]; then warn "git has uncommitted changes; a real install will refuse until they are committed or --allow-dirty is passed"
    else die "git has uncommitted changes in $T. Commit or stash first so the install is one reviewable change, or pass --allow-dirty."; fi
  fi
elif [ "$GITINIT" = "yes" ]; then
  DO_GITINIT="yes"
elif [ -z "$(ls -A "$T" 2>/dev/null)" ]; then
  die "empty folder that is not a git repository. Re-run with --git-init (Codex needs a git root to find AGENTS.md)."
else
  warn "not a git repository: no rollback through git, and Codex only reads AGENTS.md in the folder it is started in"
fi

if [ -e "$H" ]; then
  is_ours "$T" || die "$H already exists and was not installed by this harness. Nothing changed."
  MODE="upgrade"
  m="$(active_in "$T")"
  if [ -n "$m" ] && [ "$ACTIVE_OK" != "yes" ]; then
    if [ "$DRY" = "yes" ]; then warn "an AI session used the harness here $m minute(s) ago; a real upgrade will refuse until it stops (or --force-active)"
    else die "an AI session used the harness in $T $m minute(s) ago. An upgrade would replace scripts it is running. Stop that session first, or pass --force-active. Nothing changed."; fi
  fi
else
  MODE="install"
fi

for anc in "$(dirname "$T")" "$(dirname "$(dirname "$T")")"; do
  [ "$anc" = "$MAIN_DIR" ] && continue   # the main harness's own files, when it is the parent folder
  for f in CLAUDE.md CLAUDE.local.md AGENTS.md; do
    [ -f "$anc/$f" ] && warn "$anc/$f exists above the project; Claude Code also loads it, and a CLAUDE.md there can change how AGENTS.md is read"
  done
done
[ -f "$T/AGENTS.override.md" ] && warn "AGENTS.override.md exists; Codex reads it instead of AGENTS.md, so the harness block would be ignored by Codex"

# ---- plan ----
is_owned() { # harness-owned files are replaced on upgrade; everything else is seeded once
  case "$1" in
    README.md|VERSION|init.sh|init.cmd|hx.cmd|.gitattributes|.gitignore|bin/*|hooks/*) return 0;;
  esac
  return 1
}


PLAN=""; CHANGES=0
plan() { PLAN="$PLAN  $1
"; CHANGES=$(( CHANGES + 1 )); }

[ "$DO_GITINIT" = "yes" ] && plan "git init"
FILES="$(cd "$PKG/harness" && find . -type f | sed 's|^\./||' | LC_ALL=C sort)"
CREATE=""; UPDATE=""; MERGE=""; KEPT=""
MAN="$H/.seeded"; NEWMAN="$BRAIN/.manifest.$$.tmp"; : > "$NEWMAN"
trap 'rm -f "$NEWMAN"' EXIT
NL='
'; TAB="$(printf '\t')"
M="$NL$(tr -d '\r' 2>/dev/null < "$MAN")$NL"   # bash 3 compatible lookup (macOS)
man_old() { case "$M" in *"$NL$1$TAB"*) local r="${M#*"$NL$1$TAB"}"; printf '%s' "${r%%"$NL"*}";; esac; }
INPROG="no"; tr -d '\r' < "$H/features.json" 2>/dev/null | grep -q '"status": "in_progress"' && INPROG="yes"
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  if [ ! -e "$H/$rel" ]; then
    CREATE="$CREATE$rel
"; plan "create  harness/$rel"
    is_owned "$rel" || printf '%s\t%s\n' "$rel" "$(cks "$PKG/harness/$rel")" >> "$NEWMAN"
    continue
  fi
  if is_owned "$rel"; then
    same_file "$PKG/harness/$rel" "$H/$rel" || { UPDATE="$UPDATE$rel
"; plan "update  harness/$rel"; }
    continue
  fi
  old="$(man_old "$rel")"
  if [ "$rel" = "roles/index.md" ] || [ "$rel" = "skills/index.md" ]; then
    keys="$(index_missing "$PKG/harness/$rel" "$H/$rel" | while IFS= read -r r; do printf '%s ' "$(row_key "$r")"; done)"
    [ -n "$keys" ] && { MERGE="$MERGE$rel
"; plan "merge   harness/$rel: add row(s) ${keys}(the project's rows are kept)"; }
    [ -n "$old" ] && printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN"
    continue
  fi
  refreshable "$rel" || { [ -n "$old" ] && printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN"; continue; }
  case "$rel" in docs/*) if [ "$INPROG" = "yes" ] && [ -n "$old" ] && ! same_file "$PKG/harness/$rel" "$H/$rel"; then
    KEPT="$KEPT  - harness/$rel: not refreshed while a feature is in progress (its docs record compares documents); upgrade again after it is done.
"; printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN"; continue; fi;; esac
  pk="$(cks "$PKG/harness/$rel")"; hk="$(cks "$H/$rel")"
  if [ "$pk" = "$hk" ]; then
    printf '%s\t%s\n' "$rel" "$pk" >> "$NEWMAN"
  elif [ -n "$old" ] && [ "$old" = "$hk" ]; then
    UPDATE="$UPDATE$rel
"; plan "refresh harness/$rel (untouched since the harness wrote it; new version)"
    printf '%s\t%s\n' "$rel" "$pk" >> "$NEWMAN"
  else
    case "$rel" in docs/*) ;; *) KEPT="$KEPT  - harness/$rel was changed by the project, so it is kept. Compare it with $PKG/harness/$rel and merge what you need.
";; esac
    [ -n "$old" ] && printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN"
  fi
done <<EOF
$FILES
EOF
if [ -s "$NEWMAN" ] && ! same_file "$NEWMAN" "$MAN"; then MANW="yes"; plan "write   harness/.seeded (checksums of the files as the harness wrote them; lets later upgrades refresh untouched files)"; else MANW="no"; fi

AGENTS_BODY="$PKG/AGENTS.block.md"
CLAUDE_BODY="$PKG/CLAUDE.block.md"
A="$T/AGENTS.md"; C="$T/CLAUDE.md"
A_ACT=""; C_ACT=""
if [ ! -e "$A" ]; then A_ACT="create"; plan "create  AGENTS.md (harness block only)"
elif ! has_block "$A"; then A_ACT="append"; plan "append  harness block to the end of AGENTS.md (nothing else in it changes)"
elif ! block_same "$A" "$AGENTS_BODY"; then A_ACT="replace"; plan "update  harness block in AGENTS.md"
fi
if [ ! -e "$C" ]; then C_ACT="create"; plan "create  CLAUDE.md (one line: @AGENTS.md)"
elif has_block "$C"; then
  block_same "$C" "$CLAUDE_BODY" || { C_ACT="replace"; plan "update  harness block in CLAUDE.md"; }
elif tr -d '\r' < "$C" | grep -qE '^@AGENTS\.md[[:space:]]*$'; then :
else C_ACT="prepend"; plan "insert  @AGENTS.md block at the top of CLAUDE.md (nothing else in it changes)"
fi

HOOK_CREATE=""; HOOK_NOTES=""
for tool in $(printf '%s' "$HOOKS" | tr ',' ' '); do
  case "$tool" in
    claude) src="$PKG/harness/hooks/claude.settings.json"; dst=".claude/settings.json";;
    codex)  src="$PKG/harness/hooks/codex.hooks.json";     dst=".codex/hooks.json";;
    *) die "unknown --hooks value '$tool' (claude, codex)";;
  esac
  if [ ! -e "$T/$dst" ]; then
    HOOK_CREATE="$HOOK_CREATE$tool
"; plan "create  $dst (harness hooks for $tool)"
  elif ! same_file "$src" "$T/$dst"; then
    HOOK_NOTES="$HOOK_NOTES  - $dst already exists and is left untouched. Merge the entries from harness/hooks/$(basename "$src") into it by hand.
"
  fi
done

SET_TEST=""; DETECTED="no"
if [ "$TESTCMD_SET" = "yes" ]; then
  SET_TEST="$TESTCMD"; plan "set     TEST_COMMAND='$SET_TEST' in harness/config.sh"
elif [ ! -e "$H/config.sh" ]; then
  SET_TEST="$(detect_test_cmd "$T")"
  [ -n "$SET_TEST" ] && { DETECTED="yes"; plan "set     TEST_COMMAND='$SET_TEST' in harness/config.sh (detected; confirm it is right)"; }
fi
[ "$KNOWNRED" = "yes" ] && plan 'set     KNOWN_RED="yes" in harness/config.sh'

# Read-only copies of the brain (global lessons; requirement catalog for the Kickoff).
SNAPG="no"; SNAPC="no"; TMPS="$BRAIN/.install.$$.tmp"; mkdir -p "$BRAIN"
if [ -n "$(lesson_lines "$GLESSONS")" ]; then
  global_snapshot > "$TMPS"; same_file "$TMPS" "$H/memory/global.md" || { SNAPG="yes"; [ -e "$H/memory/global.md" ] && plan "write   harness/memory/global.md (copy of the brain's global lessons)"; }
fi
if [ -n "$(catalog_lines "$GCATALOG")" ]; then
  catalog_snapshot > "$TMPS"; same_file "$TMPS" "$H/memory/catalog-global.md" || { SNAPC="yes"; [ -e "$H/memory/catalog-global.md" ] && plan "write   harness/memory/catalog-global.md (copy of the brain's requirement catalog)"; }
fi
rm -f "$TMPS"

echo "Harness $VERSION -> $T  ($MODE)"
[ -n "$WARNINGS" ] && printf 'Warnings:\n%s' "$WARNINGS"
if [ "$CHANGES" -eq 0 ]; then
  echo "Nothing to change: already installed and up to date."
  [ "$DRY" = "yes" ] || { reg_set "$NAME" "$(reg_path_for "$T")" "$VERSION"; write_index; }
  [ -n "$KEPT" ] && printf 'Kept:\n%s' "$KEPT"
  [ "$DRY" = "yes" ] || main_link
  [ -n "$HOOK_NOTES" ] && printf 'Notes:\n%s' "$HOOK_NOTES"
  exit 0
fi
printf 'Plan (%s change(s)):\n%s' "$CHANGES" "$PLAN"
[ -n "$HOOK_NOTES" ] && printf 'Notes:\n%s' "$HOOK_NOTES"
[ -n "$KEPT" ] && printf 'Kept:\n%s' "$KEPT"

if [ "$DRY" = "yes" ]; then echo "Dry run: nothing was changed."; exit 0; fi
if [ "$YES" != "yes" ]; then
  if [ -t 0 ]; then
    printf 'Apply this plan? [y/N] '; read -r answer
    case "$answer" in y|Y|yes|YES) ;; *) echo "Cancelled; nothing was changed."; exit 3;; esac
  else
    echo "Not applied. Review the plan, then re-run with --yes."; exit 3
  fi
fi

# ---- apply ----
set_config() { # <KEY> <value>
  local q
  q="$(printf '%s' "$2" | sed "s/'/'\\\\''/g")"
  HX_LINE="$1='$q'" awk -v k="$1" '
    !done && index($0, k "=") == 1 { print ENVIRON["HX_LINE"]; done = 1; next }
    { print }
    END { if (!done) print ENVIRON["HX_LINE"] }' "$H/config.sh" > "$H/config.sh.tmp" && mv "$H/config.sh.tmp" "$H/config.sh"
}

[ "$DO_GITINIT" = "yes" ] && git -C "$T" init -q

printf '%s%s' "$CREATE" "$UPDATE" | while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  mkdir -p "$(dirname "$H/$rel")"
  cp "$PKG/harness/$rel" "$H/$rel"
done
printf '%s' "$MERGE" | while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  index_missing "$PKG/harness/$rel" "$H/$rel" > "$H/$rel.rows"
  index_merge "$H/$rel" "$H/$rel.rows"; rm -f "$H/$rel.rows"
done
[ "$MANW" = "yes" ] && cp "$NEWMAN" "$MAN"
main_link
rm -f "$NEWMAN"

case "$A_ACT" in create|append) append_block "$A" "$AGENTS_BODY";; replace) replace_block "$A" "$AGENTS_BODY";; esac
case "$C_ACT" in create|prepend) prepend_block "$C" "$CLAUDE_BODY";; replace) replace_block "$C" "$CLAUDE_BODY";; esac

for tool in $HOOK_CREATE; do
  case "$tool" in
    claude) mkdir -p "$T/.claude"; cp "$PKG/harness/hooks/claude.settings.json" "$T/.claude/settings.json";;
    codex)  mkdir -p "$T/.codex";  cp "$PKG/harness/hooks/codex.hooks.json" "$T/.codex/hooks.json";;
  esac
done

[ -n "$SET_TEST" ] || [ "$TESTCMD_SET" = "yes" ] && set_config TEST_COMMAND "$SET_TEST"
[ "$KNOWNRED" = "yes" ] && set_config KNOWN_RED "yes"

mkdir -p "$H/memory"
[ "$SNAPG" = "yes" ] && global_snapshot > "$H/memory/global.md"
[ "$SNAPC" = "yes" ] && catalog_snapshot > "$H/memory/catalog-global.md"

reg_set "$NAME" "$(reg_path_for "$T")" "$VERSION"
main_event "$MODE" "$NAME $VERSION"
write_index

echo
echo "Applied. Running the health check:"
echo "----------------------------------------"
HX_NO_HEARTBEAT=1 bash "$H/init.sh"; rc=$?
echo "----------------------------------------"
echo
if [ $rc -ne 0 ]; then
  echo "The harness is installed, but the health check did not pass (see above)."
  echo "If the tests were already failing before the install, and the user agrees to accept"
  echo "that for now, re-run with: --known-red --allow-dirty --yes"
fi
echo "Next steps for a person:"
[ "$DETECTED" = "yes" ] && echo "  - Confirm TEST_COMMAND in harness/config.sh is the right test command."
[ -z "$SET_TEST" ] && [ "$MODE" = "install" ] && echo "  - Set TEST_COMMAND in harness/config.sh once the project has tests."
echo "  - Register the helper agents and save (commit) the install. The AI that ran this offers"
echo "    both; or run: bash harness/bin/role.sh subagent --all, then commit harness/, AGENTS.md,"
echo "    CLAUDE.md and .claude/agents/."
[ -n "$HOOK_CREATE" ] && echo "  - Hooks: trust the project in the AI tool and approve the hooks (Codex: /hooks). They do nothing until you do."
WT="$T"; command -v cygpath >/dev/null 2>&1 && WT="$(cygpath -w "$T" 2>/dev/null || echo "$T")"
echo "  - Kickoff: close this AI, open a terminal, and type:"
echo "        cd \"$WT\""
echo "        claude"
echo "    then paste:"
echo "        Do the Kickoff for this project. Do not move any files. Ask me one question at a time."
exit 0
