#!/usr/bin/env bash
# bin/install.sh — install or upgrade the harness in one project. Safe to run again.
#
#   install.sh <project-dir> [options]
#     --dry-run          show the plan, change nothing
#     --yes              apply without asking (use after reviewing a --dry-run)
#     --profile NAME     add a profile: extra roles and documents for one kind of project
#                        (package/profiles/NAME). Remembered as PROFILE in harness/config.sh,
#                        so later upgrades keep its files up to date without this option.
#     --test-cmd "CMD"   set TEST_COMMAND (otherwise detected on first install)
#     --known-red        accept that the project's tests already fail (sets KNOWN_RED="yes")
#     --git-init         run "git init" when the folder is not a git repository
#     --hooks LIST       also install hook settings: claude, codex or claude,codex
#     --allow-dirty      proceed although git has uncommitted changes
#     --allow-nested     proceed although the folder is inside a larger git repository
#     --force-active     proceed although an AI session used the harness there in the last minutes
#
# It writes only: <project>/harness/, one marked block in AGENTS.md, one marked block in
# CLAUDE.md, and (with --hooks) a settings file that does not exist yet. Project state is never
# touched, and harness/config.sh only by --test-cmd, --known-red and --profile (PROFILE, and
# HIGH_RISK while it is empty). Seeded roles, skills and doc templates are refreshed only while
# untouched (checksums in harness/.seeded); index tables only gain missing rows.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

T=""; YES="no"; DRY="no"; TESTCMD=""; TESTCMD_SET="no"; KNOWNRED="no"
GITINIT="no"; DIRTY_OK="no"; NESTED_OK="no"; HOOKS=""; ACTIVE_OK="no"; PROFILE_ARG=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY="yes"; shift;;
    --yes) YES="yes"; shift;;
    --test-cmd) [ $# -ge 2 ] || die "--test-cmd needs a command"; TESTCMD="${2:-}"; TESTCMD_SET="yes"; shift 2;;
    --profile)
      [ $# -ge 2 ] || die "--profile needs a name. Available: $(profile_names)"
      PROFILE_ARG="$2"; shift 2
      profile_ok "$PROFILE_ARG" || die "unknown profile '$PROFILE_ARG'. Available: $(profile_names). Nothing changed.";;
    --known-red) KNOWNRED="yes"; shift;;
    --git-init) GITINIT="yes"; shift;;
    --hooks) [ $# -ge 2 ] || die "--hooks needs a list: claude,codex"; HOOKS="${2:-}"; shift 2;;
    --allow-dirty) DIRTY_OK="yes"; shift;;
    --allow-nested) NESTED_OK="yes"; shift;;
    --force-active) ACTIVE_OK="yes"; shift;;
    -h|--help) sed -n '2,22p' "${BASH_SOURCE[0]}"; exit 0;;
    -*) die "unknown option $1";;
    *) [ -z "$T" ] || die "one project at a time"; T="$1"; shift;;
  esac
done
[ -n "$T" ] || die "usage: install.sh <project-dir> [--dry-run] [--yes] ... (see --help)"
[ -d "$T" ] || die "not a folder: $T"
T="$(abs_dir "$T")"
[ "$T" = "$MAIN_DIR" ] && die "that is the main harness folder itself, not a project"
is_main "$T" && die "$T is a Main Orchestrator, not a project. To upgrade it: install-main \"$T\". Nothing changed."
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
NOTES=""
note() { NOTES="$NOTES  - $1
"; }
# A project in a temporary folder, installed by a main harness that is not in one, is a throwaway
# fixture (a test run by hand or by an agent): it is installed but not registered, so the real
# brain never lists it. HX_REGISTER_TEMP=1 registers it anyway.
NOREG=""
if [ "${HX_REGISTER_TEMP:-}" != "1" ] && in_temp "$T" && ! in_temp "$MAIN_DIR"; then
  NOREG="yes"
  note "Not registered in this main harness ($MAIN_DIR/brain): $T is in a temporary folder, so it is treated as a throwaway test project. To register it anyway: HX_REGISTER_TEMP=1."
fi
OLDVER=""; [ "$MODE" = "upgrade" ] && OLDVER="$(tr -d ' \r\n' < "$H/VERSION")"
CFG="$H/config.sh"; [ -f "$CFG" ] || CFG="$PKG/harness/config.sh"
# The profile: asked for now, or remembered in config.sh by an earlier run.
PROFILE_NAME="$PROFILE_ARG"; PROFILE_OLD="$(cfg_value "$CFG" PROFILE)"
if [ -n "$PROFILE_ARG" ]; then
  tr -d '\r' < "$CFG" | bash -n 2>/dev/null || die "harness/config.sh has a shell syntax error, so its settings cannot be read. Fix it first. Nothing changed."
elif [ -n "$PROFILE_OLD" ]; then
  if profile_ok "$PROFILE_OLD"; then PROFILE_NAME="$PROFILE_OLD"
  else warn "PROFILE in harness/config.sh names '$PROFILE_OLD', which this main harness does not have (available: $(profile_names)); its files are left as they are"; fi
fi
PDIR=""; [ -n "$PROFILE_NAME" ] && PDIR="$PROFILES/$PROFILE_NAME"

is_owned() { # harness-owned files are replaced on upgrade; everything else is seeded once
  case "$1" in
    README.md|VERSION|global-checks.tsv|init.sh|init.cmd|hx.cmd|.gitattributes|.gitignore|bin/*|hooks/*) return 0;;
  esac
  return 1
}

PLAN=""; CHANGES=0
plan() { PLAN="$PLAN  $1
"; CHANGES=$(( CHANGES + 1 )); }

[ "$DO_GITINIT" = "yes" ] && plan "git init"
FILES="$( { (cd "$PKG/harness" && find . -type f); [ -n "$PDIR" ] && [ -d "$PDIR/harness" ] && (cd "$PDIR/harness" && find . -type f); } | sed 's|^\./||' | LC_ALL=C sort -u)"
CREATE=""; UPDATE=""; MERGE=""; KEPT=""
MAN="$H/.seeded"; NEWMAN="$BRAIN/.manifest.$$.tmp"; : > "$NEWMAN"
COMP="$BRAIN/.compose.$$.tmp"; mkdir -p "$COMP/roles" "$COMP/docs"
trap 'rm -rf "$NEWMAN" "$COMP"' EXIT
NL='
'; TAB="$(printf '\t')"
M="$NL$(tr -d '\r' 2>/dev/null < "$MAN")$NL"   # bash 3 compatible lookup (macOS)
man_old() { case "$M" in *"$NL$1$TAB"*) local r="${M#*"$NL$1$TAB"}"; printf '%s' "${r%%"$NL"*}";; esac; }
INPROG="no"; tr -d '\r' 2>/dev/null < "$H/features.json" | grep -q '"status": "in_progress"' && INPROG="yes"

# The two index files are composed: the package's file plus the profile's row.
for rel in roles/index.md docs/index.md; do
  cp "$PKG/harness/$rel" "$COMP/$rel"
  rows="$PDIR/rows/${rel%%/*}-index.md"
  [ -n "$PDIR" ] && [ -f "$rows" ] || continue
  index_missing "$rows" "$COMP/$rel" > "$COMP/rows"; index_merge "$COMP/$rel" "$COMP/rows"
done
if [ -f "$H/docs/index.md" ] && [ "$(man_old docs/index.md)" = "$(cks "$H/docs/index.md")" ]; then
  # An untouched docs index is replaced as a whole: keep the rows of documents the project still
  # has (such as those of a profile that config.sh no longer names).
  index_missing "$H/docs/index.md" "$COMP/docs/index.md" | while IFS= read -r r; do
    k="$(row_key "$r" | tr -d '`')"
    [ -n "$k" ] && [ -e "$H/docs/$k" ] && printf '%s\n' "$r"
  done > "$COMP/rows"
  [ -s "$COMP/rows" ] && index_merge "$COMP/docs/index.md" "$COMP/rows"
fi
src_of() { # <rel> -> REPLY = the file to install: composed index, the profile's, else the package's
  case "$1" in roles/index.md|docs/index.md) REPLY="$COMP/$1"; return;; esac
  if [ -n "$PDIR" ] && [ -f "$PDIR/harness/$1" ]; then REPLY="$PDIR/harness/$1"; else REPLY="$PKG/harness/$1"; fi
}
rows_for() { # <index rel> -> the rows to add to a project's own copy
  case "$1" in
    docs/index.md) [ -n "$PDIR" ] && [ -f "$PDIR/rows/docs-index.md" ] && index_missing "$PDIR/rows/docs-index.md" "$H/$1";;
    *) src_of "$1"; index_missing "$REPLY" "$H/$1";;
  esac
}
plan_merge() { # <index rel> <keys>
  MERGE="$MERGE$1
"; plan "merge   harness/$1: add row(s) ${2}(the project's rows are kept)"
}
role_gate() { # <rel> <source>: a role every feature must pass appears while one is being built
  case "$1" in roles/*) ;; *) return 0;; esac
  [ "$INPROG" = "yes" ] && role_always "$2" && ! role_always "$H/$1" || return 0
  local n="${1#roles/}"; n="${n%.md}"
  warn "a feature is in progress, and the new role $n is required for every feature: that feature will also need a PASS report from $n before it can be done"
}

# Every checksum the plan needs, from one cksum run (each process start is slow on Windows).
CKS_FILES=()
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  src_of "$rel"; CKS_FILES+=("$REPLY"); [ -f "$H/$rel" ] && CKS_FILES+=("$H/$rel")
done <<EOF
$FILES
EOF
cks_batch "${CKS_FILES[@]}"
man_get() { REPLY=""; case "$M" in *"$NL$1$TAB"*) REPLY="${M#*"$NL$1$TAB"}"; REPLY="${REPLY%%"$NL"*}";; esac; }

while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  src_of "$rel"; src="$REPLY"
  if [ ! -e "$H/$rel" ]; then
    role_gate "$rel" "$src"
    CREATE="$CREATE$rel
"; plan "create  harness/$rel"
    is_owned "$rel" || { cks_get "$src"; printf '%s\t%s\n' "$rel" "$REPLY" >> "$NEWMAN"; }
    continue
  fi
  if is_owned "$rel"; then
    cks_get "$src"; pk="$REPLY"; cks_get "$H/$rel"
    [ "$pk" = "$REPLY" ] || { UPDATE="$UPDATE$rel
"; plan "update  harness/$rel"; }
    continue
  fi
  man_get "$rel"; old="$REPLY"
  if [ "$rel" = "roles/index.md" ] || [ "$rel" = "skills/index.md" ]; then
    keys="$(rows_for "$rel" | while IFS= read -r r; do printf '%s ' "$(row_key "$r")"; done)"
    [ -n "$keys" ] && plan_merge "$rel" "$keys"
    [ -n "$old" ] && printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN"
    continue
  fi
  refreshable "$rel" || { [ -n "$old" ] && printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN"; continue; }
  cks_get "$src"; pk="$REPLY"; cks_get "$H/$rel"; hk="$REPLY"
  case "$rel" in docs/*) if [ "$INPROG" = "yes" ] && [ -n "$old" ] && [ "$old" = "$hk" ] && [ "$pk" != "$hk" ]; then
    if [ "$rel" = "docs/index.md" ]; then   # the profile's row is added now; the rest of a new version waits
      keys="$(rows_for "$rel" | while IFS= read -r r; do printf '%s ' "$(row_key "$r")"; done)"
      if [ -n "$keys" ]; then
        plan_merge "$rel" "$keys"
        rows_for "$rel" > "$COMP/rows"; cp "$H/$rel" "$COMP/held"; index_merge "$COMP/held" "$COMP/rows"
        old="$(cks "$COMP/held")"   # what the harness writes, so the file still counts as untouched
      fi
    fi
    [ "$old" = "$pk" ] || KEPT="$KEPT  - harness/$rel: not refreshed while a feature is in progress (its docs record compares documents); upgrade again after it is done.
"; printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN"; continue; fi;; esac
  if [ "$pk" = "$hk" ]; then
    printf '%s\t%s\n' "$rel" "$pk" >> "$NEWMAN"
  elif [ -n "$old" ] && [ "$old" = "$hk" ]; then
    role_gate "$rel" "$src"
    UPDATE="$UPDATE$rel
"; plan "refresh harness/$rel (untouched since the harness wrote it; new version)"
    printf '%s\t%s\n' "$rel" "$pk" >> "$NEWMAN"
  else
    if [ "$rel" = "docs/index.md" ]; then   # the project's own index: it only gains the profile's row
      keys="$(rows_for "$rel" | while IFS= read -r r; do printf '%s ' "$(row_key "$r")"; done)"
      [ -n "$keys" ] && plan_merge "$rel" "$keys"
    fi
    show="yes"; case "$rel" in docs/*) [ "$src" = "$PDIR/harness/$rel" ] || show="no";; esac
    [ "$show" = "yes" ] && KEPT="$KEPT  - harness/$rel was changed by the project, so it is kept. Compare it with $src and merge what you need.
"
    [ -n "$old" ] && printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN"
  fi
done <<EOF
$FILES
EOF
# Files of a profile that is not active now keep their checksums, so they can be refreshed again later.
[ -f "$MAN" ] && while IFS="$TAB" read -r rel old; do
  [ -n "$rel" ] && [ -n "$old" ] && [ -f "$H/$rel" ] || continue
  case "$NL$FILES$NL" in *"$NL$rel$NL"*) ;; *) printf '%s\t%s\n' "$rel" "$old" >> "$NEWMAN";; esac
done <<EOF
$M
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

HOOK_CREATE=""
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
    note "$dst already exists and is left untouched. Merge the entries from harness/hooks/$(basename "$src") into it by hand."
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

# The profile's two settings. Only an explicit --profile writes them; later runs just read PROFILE.
SET_PROFILE="no"; SET_RISK=""
if [ -n "$PROFILE_ARG" ]; then
  [ "$PROFILE_OLD" = "$PROFILE_ARG" ] || { SET_PROFILE="yes"; plan "set     PROFILE='$PROFILE_ARG' in harness/config.sh ($(cfg_value "$PDIR/profile.sh" PROFILE_DESC))"; }
  want="$(cfg_value "$PDIR/profile.sh" PROFILE_HIGH_RISK)"; have="$(cfg_value "$CFG" HIGH_RISK)"
  if [ -n "$want" ] && [ -z "$(printf '%s' "$have" | tr -d ' \t')" ]; then
    SET_RISK="$want"; plan "set     HIGH_RISK in harness/config.sh to the profile's $(printf '%s' "$want" | wc -w | tr -d ' ') path patterns (a task that touches one is high risk; list: package/profiles/$PROFILE_ARG/profile.sh)"
  elif [ -n "$want" ]; then
    miss=""; set -f
    for w in $want; do case " $have " in *" $w "*) ;; *) miss="$miss $w";; esac; done
    set +f
    [ -n "$miss" ] && note "HIGH_RISK in harness/config.sh is already set and is kept. The profile also suggests:$miss"
  fi
fi
if [ "$MODE" = "install" ]; then
  par="$(cfg_value "$CFG" PARALLEL)"; par="${par//[!0-9]/}"
  [ "${par:-1}" -gt 1 ] && note "Team mode is on (PARALLEL=$par): up to $par features are built at once. The harness commits them on its own harness/<id> branches and fast-forwards your branch when a feature built in a batch is done. For one feature at a time and no commits by the harness, set PARALLEL=1 in harness/config.sh."
else
  from14="no"; version_lt "$OLDVER" 1.5.0 && from14="yes"
  { [ "$from14" = "yes" ] || [ "$SET_PROFILE" = "yes" ]; } && [ -d "$T/.claude/agents" ] \
    && note "Refresh the registered Claude Code helpers after the upgrade: bash harness/bin/role.sh subagent --all"
  [ "$from14" = "yes" ] && [ -n "$(cfg_value "$CFG" SHARED)" ] && note "SHARED in harness/config.sh is still read. New projects use two settings instead: SHARED_FILES (files and folders) and SERIAL_RESOURCES (things used one at a time, such as a test database)."
fi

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
  [ "$DRY" = "yes" ] || [ -n "$NOREG" ] || { reg_set "$NAME" "$(reg_path_for "$T")" "$VERSION"; write_index; }
  [ -n "$KEPT" ] && printf 'Kept:\n%s' "$KEPT"
  [ "$DRY" = "yes" ] || main_link
  [ -n "$NOTES" ] && printf 'Notes:\n%s' "$NOTES"
  exit 0
fi
printf 'Plan (%s change(s)):\n%s' "$CHANGES" "$PLAN"
[ -n "$NOTES" ] && printf 'Notes:\n%s' "$NOTES"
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
# set_config <KEY> <value> — change the last line that sets KEY (that one wins; its comment and line
# ending stay), or add one. When something else in the file still decides the value, such as an
# indented line or text over several lines, the setting is added at the end instead.
set_config() {
  local q how
  q="$(printf '%s' "$2" | sed "s/'/'\\\\''/g")"
  for how in replace append; do
    HX_LINE="$1='$q'" awk -v k="$1" -v how="$how" '
      { line[NR] = $0; if ($0 ~ /\r$/) cr = "\r"; if (how == "replace" && index($0, k "=") == 1) at = NR }
      END {
        for (i = 1; i <= NR; i++) {
          if (i != at) { print line[i]; continue }
          tail = line[i]; e = sub(/\r$/, "", tail) ? "\r" : ""
          if (match(tail, /^[A-Z_]+=("[^"]*"|\047[^\047]*\047|[^ \t"\047#]*)[ \t]+#/)) {
            tail = substr(tail, length(k) + 2)
            if (match(tail, /^("[^"]*"|\047[^\047]*\047|[^ \t"\047#]*)/)) tail = substr(tail, RLENGTH + 1)
          } else tail = ""
          print ENVIRON["HX_LINE"] tail e
        }
        if (!at) print ENVIRON["HX_LINE"] cr
      }' "$H/config.sh" > "$H/config.sh.tmp" || { rm -f "$H/config.sh.tmp"; return 1; }
    [ "$how" = "append" ] || [ "$(cfg_value "$H/config.sh.tmp" "$1")" = "$2" ] && break
  done
  mv "$H/config.sh.tmp" "$H/config.sh"
}

[ "$DO_GITINIT" = "yes" ] && git -C "$T" init -q

# One mkdir for every folder, then one cp per folder (each process start is slow on Windows). A file
# keeps its name: every source path ends with its own rel.
CP_DIRS=(); CP_DIR=""; CP_SRC=()
cp_flush() { [ ${#CP_SRC[@]} -eq 0 ] || cp -- "${CP_SRC[@]}" "$CP_DIR/"; CP_SRC=(); }
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  d="$H/$rel"; CP_DIRS+=("${d%/*}")
done <<EOF
$CREATE$UPDATE
EOF
[ ${#CP_DIRS[@]} -eq 0 ] || mkdir -p -- "${CP_DIRS[@]}"
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  d="$H/$rel"; d="${d%/*}"
  [ "$d" = "$CP_DIR" ] || { cp_flush; CP_DIR="$d"; }
  src_of "$rel"; CP_SRC+=("$REPLY")
done <<EOF
$(printf '%s%s' "$CREATE" "$UPDATE" | LC_ALL=C sort)
EOF
cp_flush
printf '%s' "$MERGE" | while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  rows_for "$rel" > "$H/$rel.rows"
  index_merge "$H/$rel" "$H/$rel.rows"; rm -f "$H/$rel.rows"
done
[ "$MANW" = "yes" ] && cp "$NEWMAN" "$MAN"
main_link
# A feature in progress compares the global checks with their checksum at its start: this upgrade replaced them.
case "$NL$CREATE$UPDATE" in *"${NL}global-checks.tsv$NL"*)
  for f in "$H"/progress/checksbase_*; do
    [ -f "$f" ] && [ "$(wc -l < "$f" | tr -d ' ')" -ge 2 ] || continue
    { head -n 1 "$f"; cks "$H/global-checks.tsv"; } > "$f.tmp" && mv "$f.tmp" "$f"
  done;;
esac
rm -rf "$NEWMAN" "$COMP"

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
[ "$SET_PROFILE" = "yes" ] && set_config PROFILE "$PROFILE_ARG"
[ -n "$SET_RISK" ] && set_config HIGH_RISK "$SET_RISK"

mkdir -p "$H/memory"
[ "$SNAPG" = "yes" ] && global_snapshot > "$H/memory/global.md"
[ "$SNAPC" = "yes" ] && catalog_snapshot > "$H/memory/catalog-global.md"

[ -n "$NOREG" ] || reg_set "$NAME" "$(reg_path_for "$T")" "$VERSION"
[ -n "$NOREG" ] || main_event "$MODE" "$NAME $VERSION"
[ -n "$NOREG" ] || write_index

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
