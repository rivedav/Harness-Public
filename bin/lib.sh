#!/usr/bin/env bash
# bin/lib.sh — shared helpers for the main harness scripts. Sourced, not run.

# Paths are kept in one canonical form (on Windows: C:/... from "pwd -W") so comparisons hold.
abs_dir() { ( cd "$1" 2>/dev/null && { pwd -W 2>/dev/null || pwd; } ); }
MAIN_DIR="$(abs_dir "$(dirname "${BASH_SOURCE[0]}")/..")"
PKG="$MAIN_DIR/package"
BRAIN="$MAIN_DIR/brain"
REGISTRY="$BRAIN/registry.tsv"
GLESSONS="$BRAIN/lessons.md"
GRETIRED="$BRAIN/retired.md"   # brain lessons removed by curate; never promoted again
MEVENTS="$BRAIN/events.log"

die()   { echo "harness: $1" >&2; exit 1; }
now()   { date -u +%Y-%m-%dT%H:%M:%SZ; }
today() { date +%Y-%m-%d; }
main_event() { mkdir -p "$BRAIN"; printf '%s\t%s\t%s\n' "$(now)" "$1" "${2:-}" >> "$MEVENTS"; }
pkg_version() { tr -d '\r\n' < "$PKG/harness/VERSION"; }

# ---- registry: name <TAB> path <TAB> version <TAB> installed ----
# A project next to the main harness folder is stored as ../name so the whole
# parent folder can be moved; any other project is stored by absolute path.
reg_init() {
  mkdir -p "$BRAIN"
  [ -f "$REGISTRY" ] || printf '# name\tpath\tversion\tinstalled\n' > "$REGISTRY"
}
reg_list() { [ -f "$REGISTRY" ] && tr -d '\r' < "$REGISTRY" | grep -v '^#' | grep -v '^[[:space:]]*$' || true; }
# in_temp <absolute dir> — true when the folder is under a temporary folder: /tmp, /var/tmp, macOS's
# /private/tmp and /var/folders, Windows' AppData/Local/Temp, or $TMPDIR/$TEMP/$TMP. HX_TEMP_DIRS
# (space-separated folders) replaces that list; the tests use it.
in_temp() {
  local p d l
  p="$(printf '%s/' "$1" | tr 'A-Z\\' 'a-z/' | sed 's|^\([a-z]\):/|/\1/|')"
  if [ -n "${HX_TEMP_DIRS:-}" ]; then l="$HX_TEMP_DIRS"
  else l="/tmp /var/tmp /private/tmp /private/var/folders /var/folders ${TMPDIR:-} ${TEMP:-} ${TMP:-}"
    case "$p" in */appdata/local/temp/*) return 0;; esac
  fi
  for d in $l; do
    d="$(printf '%s/' "$d" | tr 'A-Z\\' 'a-z/' | sed 's|^\([a-z]\):/|/\1/|')"; d="${d%/}"; [ -n "$d" ] || continue
    case "$p" in "$d"/*) return 0;; esac
  done
  return 1
}
reg_path_for() { # <absolute project dir>
  if [ "$(dirname "$1")" = "$(dirname "$MAIN_DIR")" ]; then echo "../$(basename "$1")"
  elif [ "$(dirname "$1")" = "$MAIN_DIR" ]; then echo "./$(basename "$1")"
  else echo "$1"; fi
}
reg_resolve() { # <stored path>
  case "$1" in
    /*|[A-Za-z]:*) echo "$1";;
    *) abs_dir "$MAIN_DIR/$1" || echo "$MAIN_DIR/$1";;
  esac
}
reg_remove() { # <stored path>
  reg_init
  awk -F '\t' -v p="$1" '/^#/ || $2 != p' "$REGISTRY" > "$REGISTRY.tmp" && mv "$REGISTRY.tmp" "$REGISTRY"
}
reg_set() { # <name> <stored path> <version>
  local installed
  reg_init
  installed="$(reg_list | awk -F '\t' -v p="$2" '$2 == p { print $4 }' | head -n 1)"
  [ -n "$installed" ] || installed="$(today)"
  reg_remove "$2"
  printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$installed" >> "$REGISTRY"
}

# ---- managed blocks in AGENTS.md / CLAUDE.md ----
# <!-- harness:begin [nonl] [new] --> ... <!-- harness:end -->
#   new  = the installer created the file (uninstall deletes it if nothing else is left)
#   nonl = the file had no final newline before the block was appended
BLOCK_BEGIN_RE='^<!-- harness:begin( nonl| new)* -->$'

has_block()   { [ -f "$1" ] && tr -d '\r' < "$1" | grep -qE "$BLOCK_BEGIN_RE"; }
block_flags() { tr -d '\r' < "$1" | sed -nE 's/^<!-- harness:begin(( nonl| new)*) -->$/\1/p' | head -n 1; }
block_body()  {
  tr -d '\r' < "$1" | awk '
    /^<!-- harness:begin( nonl| new)* -->$/ { f = 1; next }
    /^<!-- harness:end -->$/ { f = 0 }
    f'
}
block_same() { # <file> <body file>
  [ "$(block_body "$1")" = "$(tr -d '\r' < "$2")" ]
}

append_block() { # <file> <body file>   (block goes at the end)
  local f="$1" flags=""
  if [ ! -e "$f" ]; then
    flags=" new"
  elif [ -s "$f" ]; then
    if [ -n "$(tail -c 1 "$f")" ]; then flags=" nonl"; printf '\n' >> "$f"; fi
    printf '\n' >> "$f"
  fi
  { printf '<!-- harness:begin%s -->\n' "$flags"; tr -d '\r' < "$2"; printf '<!-- harness:end -->\n'; } >> "$f"
}

prepend_block() { # <file> <body file>   (block goes at the top)
  local f="$1"
  if [ ! -e "$f" ]; then
    { printf '<!-- harness:begin new -->\n'; tr -d '\r' < "$2"; printf '<!-- harness:end -->\n'; } > "$f"
  else
    { printf '<!-- harness:begin -->\n'; tr -d '\r' < "$2"; printf '<!-- harness:end -->\n\n'; cat "$f"; } > "$f.hx.tmp" \
      && mv "$f.hx.tmp" "$f"
  fi
}

replace_block() { # <file> <body file>
  awk -v bf="$2" '
    { l = $0; sub(/\r$/, "", l) }
    l ~ /^<!-- harness:begin( nonl| new)* -->$/ {
      print
      while ((getline x < bf) > 0) { sub(/\r$/, "", x); print x }
      close(bf); skip = 1; next
    }
    l == "<!-- harness:end -->" { skip = 0; print; next }
    !skip { print }' "$1" > "$1.hx.tmp" && mv "$1.hx.tmp" "$1"
}

remove_block() { # <file> append|prepend   (restores the file to what it was)
  local f="$1" flags
  has_block "$f" || return 0
  flags="$(block_flags "$f")"
  awk -v mode="$2" '
    function flush() { if (have) print prev; have = 0 }
    { l = $0; sub(/\r$/, "", l) }
    skip { if (l == "<!-- harness:end -->") { skip = 0; after = 1 } next }
    l ~ /^<!-- harness:begin( nonl| new)* -->$/ {
      if (mode == "append" && have && prevblank) have = 0
      flush(); skip = 1; next
    }
    after { after = 0; if (mode == "prepend" && l == "") next }
    { flush(); prev = $0; prevblank = (l == ""); have = 1 }
    END { flush() }' "$f" > "$f.hx.tmp"
  case "$flags" in *nonl*) printf '%s' "$(cat "$f.hx.tmp")" > "$f.hx.tmp2" && mv "$f.hx.tmp2" "$f.hx.tmp";; esac
  case "$flags" in
    *new*)
      if grep -q '[^[:space:]]' "$f.hx.tmp"; then mv "$f.hx.tmp" "$f"; else rm -f "$f.hx.tmp" "$f"; fi;;
    *) mv "$f.hx.tmp" "$f";;
  esac
}

# ---- lessons ----
# Project line: - L0001 | date | project|global | tag | text
# Brain line:   - G0001 | date | source project | tag | text
lesson_lines() { [ -f "$1" ] && tr -d '\r' < "$1" | grep -E '^- [LG][0-9]+ \| ' || true; }
lesson_texts() { lesson_lines "$1" | sed -E 's/^- [LG][0-9]+ \| [^|]* \| [^|]* \| [^|]* \| //'; }
norm_stream()  { tr '[:upper:]' '[:lower:]' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//'; }

brain_init() {
  mkdir -p "$BRAIN"
  [ -f "$GLESSONS" ] || printf '# Global lessons\n\nThe main brain. Written by sync and by `learn`. One line per lesson.\nFormat: `- G0001 | date | source project | tag | text`\n\n' > "$GLESSONS"
}
brain_has() { # <text> — true if the brain has it, or retired it
  local want; want="$(printf '%s' "$1" | norm_stream)"
  { lesson_texts "$GLESSONS"
    [ -f "$GRETIRED" ] && tr -d '\r' < "$GRETIRED" | grep -E '^- G[0-9]+ \| ' \
      | awk '{ n = split($0, p, " [|] "); t = p[7]; for (i = 8; i <= n; i++) t = t " | " p[i]; print t }'
  } | norm_stream | grep -Fxq -- "$want"
}
brain_add() { # <source> <tag> <text>  -> prints the new id, or nothing if it was already there
  local max id
  brain_init
  brain_has "$3" && return 0
  max="$( { lesson_lines "$GLESSONS"; [ -f "$GRETIRED" ] && tr -d '\r' < "$GRETIRED" | grep -E '^- G[0-9]+ \| '; } | sed -E 's/^- G0*([0-9]+) .*$/\1/' | sort -n | tail -n 1)"
  id="$(printf 'G%04d' $(( ${max:-0} + 1 )))"
  printf -- '- %s | %s | %s | %s | %s\n' "$id" "$(today)" "$1" "$2" "$3" >> "$GLESSONS"
  echo "$id"
}

# same_file <a> <b> — equal content, ignoring line-ending style (git may check files out as CRLF).
same_file() { [ -f "$1" ] && [ -f "$2" ] && [ "$(tr -d '\r' < "$1" | cksum)" = "$(tr -d '\r' < "$2" | cksum)" ]; }

# is_ours <project dir> — true when harness/ there was installed by this harness.
is_ours() { [ -f "$1/harness/VERSION" ] && [ -f "$1/harness/bin/lib.sh" ]; }

# is_main <dir> — true when the folder is a Main Orchestrator (a main harness), not a project.
is_main() { [ -f "$1/bin/install-all.sh" ] && [ -f "$1/package/harness/VERSION" ]; }

# ---- project detection (read-only) ----
detect_test_cmd() {
  local d="$1"
  if [ -f "$d/package.json" ] && grep -q '"test"[[:space:]]*:' "$d/package.json" && ! grep -q 'no test specified' "$d/package.json"; then
    if   [ -f "$d/pnpm-lock.yaml" ]; then echo "pnpm test"
    elif [ -f "$d/yarn.lock" ]; then echo "yarn test"
    elif [ -f "$d/bun.lockb" ] || [ -f "$d/bun.lock" ]; then echo "bun test"
    else echo "npm test"; fi
  elif [ -f "$d/go.mod" ]; then echo "go test ./..."
  elif [ -f "$d/Cargo.toml" ]; then echo "cargo test"
  elif [ -f "$d/pyproject.toml" ] || [ -f "$d/pytest.ini" ] || [ -f "$d/setup.py" ] || [ -f "$d/tox.ini" ]; then echo "pytest -q"
  elif ls "$d"/*.sln "$d"/*.csproj >/dev/null 2>&1; then echo "dotnet test"
  elif [ -f "$d/pom.xml" ]; then echo "mvn -q test"
  elif [ -f "$d/gradlew" ]; then echo "./gradlew test"
  elif [ -f "$d/Makefile" ] && grep -qE '^test:' "$d/Makefile"; then echo "make test"
  fi
}

detect_stack() { # <project dir> -> short label
  local d="$1" s=""
  [ -f "$d/package.json" ] && s="$s node"
  { [ -f "$d/pyproject.toml" ] || [ -f "$d/requirements.txt" ] || [ -f "$d/setup.py" ]; } && s="$s python"
  [ -f "$d/go.mod" ] && s="$s go"
  [ -f "$d/Cargo.toml" ] && s="$s rust"
  ls "$d"/*.sln "$d"/*.csproj >/dev/null 2>&1 && s="$s dotnet"
  { [ -f "$d/pom.xml" ] || [ -f "$d/build.gradle" ] || [ -f "$d/build.gradle.kts" ]; } && s="$s java"
  [ -n "$s" ] || s=" unknown"
  echo "${s# }"
}

# write_index — regenerate brain/INDEX.md, the readable list of every registered project.
write_index() {
  local out="$BRAIN/INDEX.md" name path version installed dir
  reg_init
  {
    printf '# Project index\n\nGenerated by the main harness on %s. Do not edit; it is rewritten by install, uninstall and sync.\n\n' "$(today)"
    printf '| Project | Path | Stack | Harness | Test command | Pending | In progress | Done | Waiting on user | Lessons |\n|---|---|---|---|---|---|---|---|---|---|\n'
    while IFS="$(printf '\t')" read -r name path version installed; do
      [ -n "$name" ] || continue
      dir="$(reg_resolve "$path")"
      if ! is_ours "$dir"; then printf '| %s | `%s` | | not found | | | | | | |\n' "$name" "$path"; continue; fi
      (
        stack="$(detect_stack "$dir")"
        HX_WSL=0   # read it here: a 1.7.0+ lib.sh would otherwise re-run the calling script in WSL
        . "$dir/harness/bin/lib.sh"
        printf '| %s | `%s` | %s | %s | `%s` | %s | %s | %s | %s | %s |\n' "$name" "$path" "$stack" \
          "$(tr -d '\r\n' < "$dir/harness/VERSION")" "${TEST_COMMAND:-not set}" \
          "$(count_status pending)" "$(count_status in_progress)" "$(count_status done)" \
          "$(ls "$dir"/harness/progress/question_F*.md 2>/dev/null | wc -l | tr -d " ")" "$(lesson_lines "$LESSONS" | wc -l | tr -d ' ')"
      )
    done <<EOT
$(reg_list)
EOT
  } > "$out.tmp" && mv "$out.tmp" "$out"
}

# ---- 1.2.0: requirement catalog, session lock, snapshots ----
GCATALOG="$BRAIN/catalog.md"   # requirements every new application should consider
# Line format: - R0001 | date | source project | tag | text
catalog_lines() { [ -f "$1" ] && tr -d '\r' < "$1" | grep -E '^- [CR][0-9]+ \| ' || true; }
catalog_texts() { catalog_lines "$1" | sed -E 's/^- [CR][0-9]+ \| [^|]* \| [^|]* \| [^|]* \| //'; }
catalog_init() {
  mkdir -p "$BRAIN"
  [ -f "$GCATALOG" ] || printf '# Requirement catalog\n\nRequirements that projects found every application should consider. Written by sync and\n`hm catalog add`. The Kickoff of every new project goes through them.\nFormat: `- R0001 | date | source project | tag | text`\n\n' > "$GCATALOG"
}
catalog_has() { local want; want="$(printf '%s' "$1" | norm_stream)"; catalog_texts "$GCATALOG" | norm_stream | grep -Fxq -- "$want"; }
catalog_add() { # <source> <tag> <text> -> prints the new id, or nothing if already there
  local max id
  catalog_init
  catalog_has "$3" && return 0
  max="$(catalog_lines "$GCATALOG" | sed -E 's/^- R0*([0-9]+) .*$/\1/' | sort -n | tail -n 1)"
  id="$(printf 'R%04d' $(( ${max:-0} + 1 )))"
  printf -- '- %s | %s | %s | %s | %s\n' "$id" "$(today)" "$1" "$2" "$3" >> "$GCATALOG"
  echo "$id"
}

# Snapshots the main harness writes into a project (read-only copies there).
global_snapshot() {
  printf '# Global lessons (read-only copy)\n\n'
  printf 'Written by the main harness `sync`. Do not edit here.\n'
  printf 'To propose one from this project: `bash harness/bin/learn.sh --global "..."`.\n\n'
  lesson_lines "$GLESSONS"
}
catalog_snapshot() {
  printf '# Requirement catalog (read-only copy)\n\nWritten by the main harness `sync` and `install`. Do not edit here.\n'
  printf 'To add one from this project: `bash harness/bin/catalog.sh add "..."`.\n\n'
  catalog_lines "$GCATALOG"
}

# active_in <project dir> -> minutes since the project's last harness action, if within ACTIVE_MINUTES
active_in() {
  local f="$1/harness/progress/.active" e m lim=30 c
  [ -f "$f" ] || return 0
  c="$(tr -d '\r' < "$1/harness/config.sh" 2>/dev/null | sed -nE 's/^ACTIVE_MINUTES=["]?([0-9]+).*/\1/p' | tail -n 1)"
  [ -n "$c" ] && lim="$c"
  read -r e _ < "$f"; e="${e%$'\r'}"; case "$e" in ""|*[!0-9]*) return 0;; esac   # "<epoch> <pid> [runtime]"; older: the epoch alone
  m=$(( ( $(date +%s) - e ) / 60 ))
  [ "$m" -lt "$lim" ] && echo "$m"
}

# busy_reason <project dir> -> REPLY: why sync-all leaves the project alone, or "" when it is idle. Read-only, and in
# doubt it is busy: an upgrade replaces the scripts and rules that a running batch or feature works with.
UNSAVED_UPGRADE="uncommitted changes in AGENTS.md or CLAUDE.md (an upgrade not committed yet?)"
busy_reason() {
  local h="$1/harness" m f
  REPLY=""
  is_ours "$1" || { REPLY="no harness found there"; return 0; }
  m="$(active_in "$1")"; [ -z "$m" ] || { REPLY="an AI session used the harness $m minute(s) ago"; return 0; }
  [ ! -e "$h/progress/.batch" ] || { REPLY="an open batch"; return 0; }
  [ ! -e "$h/progress/integration.tsv" ] || { REPLY="an open integration branch"; return 0; }
  [ -f "$h/features.json" ] || { REPLY="harness/features.json is missing"; return 0; }
  ! tr -d '\r' < "$h/features.json" | grep -q '"status": *"in_progress"' || { REPLY="a feature in progress"; return 0; }
  for f in "$h"/progress/parked_*; do [ ! -e "$f" ] || { REPLY="a parked feature (${f##*/parked_})"; return 0; }; done
  m="$(GIT_OPTIONAL_LOCKS=0 git -C "$1" status --porcelain -- . ":(exclude)harness" 2>/dev/null)" || { REPLY="git cannot read it (an upgrade could not be undone)"; return 0; }
  [ -n "$m" ] || return 0
  REPLY="uncommitted changes outside harness/"
  printf '%s\n' "$m" | grep -qvE '^.. "?(.*/)?(AGENTS|CLAUDE)\.md"?$' || REPLY="$UNSAVED_UPGRADE"
  return 0
}
# in_list <name> <comma list>
in_list() { case ",$2," in *",$1,"*) return 0;; esac; return 1; }

# ---- 1.8.0: global checks ----
GCHECKS="$PKG/harness/global-checks.tsv"      # cause TAB command TAB date: every project runs them
PROMOTED_CHECKS="$BRAIN/promoted-checks.tsv"  # cause TAB approved at TAB project TAB command: every cause ever promoted (private)
check_lines() { [ -f "$1" ] && tr -d '\r' < "$1" | awk -F '\t' '$1 !~ /^#/ && $1 != "" && $2 != ""' || true; }
# check_private <cause and command> -> REPLY: what in it belongs to this computer or to one project. package/ is copied to
# other main harnesses (install-main), also public ones, so such a command is never promoted.
check_private() {
  REPLY=""
  if printf '%s' "$1" | grep -qE '(^|[^A-Za-z0-9_.])(/(home|Users|root|mnt|opt|srv|var|tmp|etc|data|private|Volumes|usr/local)/|/[A-Za-z]/[A-Za-z]|~/|[A-Za-z]:[\\/])'; then REPLY="an absolute path"; return 0; fi
  REPLY="$(reg_list | CMD="$1" awk -F '\t' '
    length($1) >= 4 { n = tolower($1); s = " " tolower(ENVIRON["CMD"]) " "
      while ((i = index(s, n)) > 0) {
        if (substr(s, i - 1, 1) !~ /[a-z0-9]/ && substr(s, i + length(n), 1) !~ /[a-z0-9]/) { print "the project name " $1; exit }
        s = " " substr(s, i + length(n)) } }')"
  [ -n "$REPLY" ]
}

# json_str <text> — a JSON string literal.
json_str() {
  printf '"%s"' "$(printf '%s' "$1" | tr -d '\r' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/\t/\\t/g' | tr -d '\000-\010\013\014\016-\037' | awk 'NR > 1 { printf "\\n" } { printf "%s", $0 }')"
}

# ---- 1.2.2: seeded-file manifest and index row merge ----
# cks <file> -> checksum with CR removed (a Windows checkout reads the same as the original).
cks() { tr -d '\r' < "$1" 2>/dev/null | cksum | cut -d ' ' -f 1; }
# cks_batch <file>... — the cks of many files from one cksum run (on Windows every process start is
# slow). A file with a CR goes through cks on its own, so the value is the same as cks gives.
# cks_get <file> -> REPLY: the batched value, else cks. Batch again after a file changes.
CKS_MAP=""
cks_batch() {
  local nl tab cr f crs
  local -a plain=()
  nl='
'; tab=$'\t'; cr=$'\r'
  [ $# -gt 0 ] || return 0
  crs="$nl$(LC_ALL=C grep -lU -e "$cr" -- "$@" 2>/dev/null)$nl"
  for f in "$@"; do
    [ -f "$f" ] || continue
    case "$crs" in *"$nl$f$nl"*) CKS_MAP="$CKS_MAP$nl$f$tab$(cks "$f")";; *) plain+=("$f");; esac
  done
  [ ${#plain[@]} -eq 0 ] || CKS_MAP="$CKS_MAP$nl$(cksum -- "${plain[@]}" | awk '{ c = $1; sub(/^[^ ]+ [^ ]+ /, ""); print $0 "\t" c }')"
  CKS_MAP="$CKS_MAP$nl"
}
cks_get() {
  local nl tab r
  nl='
'; tab=$'\t'
  case "$CKS_MAP" in *"$nl$1$tab"*) r="${CKS_MAP#*"$nl$1$tab"}"; REPLY="${r%%"$nl"*}";; *) REPLY="$(cks "$1")";; esac
}
# manifest_get <manifest> <rel> -> the checksum the file had when the harness last wrote it.
manifest_get() { [ -f "$1" ] && tr -d '\r' < "$1" | awk -F '\t' -v r="$2" '$1 == r { print $2; exit }'; }
# refreshable <rel> -> a project-owned file that is replaced on upgrade while still untouched.
refreshable() {
  case "$1" in
    roles/index.md|skills/index.md|skills/global/*) return 1;;
    roles/*|skills/*|docs/*) return 0;;
  esac
  return 1
}
# index_rows <file> -> data rows of the first table (no header, no separator).
index_rows() {
  tr -d '\r' < "$1" | awk '/^\|/ { t++; if (t > 2) print; next } t { exit }'
}
# row_key <row> -> first cell, trimmed.
row_key() { printf '%s\n' "$1" | awk -F '|' '{ k = $2; gsub(/^[ \t]+|[ \t]+$/, "", k); print k }'; }
# index_missing <package index> <project index> -> rows of the package's first table whose key is in
# no table row of the project's file.
index_missing() {
  tr -d '\r' < "$2" | awk -F '|' '/^\|/ { k = $2; gsub(/^[ \t]+|[ \t]+$/, "", k); print k }' > "$BRAIN/.keys.$$"
  tr -d '\r' < "$1" | awk -F '|' -v kf="$BRAIN/.keys.$$" 'BEGIN { while ((getline l < kf) > 0) have[l] = 1 }
    /^\|/ { t++; if (t > 2) { k = $2; gsub(/^[ \t]+|[ \t]+$/, "", k); if (!(k in have)) print } next } t { exit }'
  rm -f "$BRAIN/.keys.$$"
}
# index_merge <project index> <rows file> -> insert the rows after the first table's last row.
index_merge() {
  tr -d '\r' < "$1" | awk -v rf="$2" '
    function flush() { while ((getline l < rf) > 0) print l; close(rf); done = 1 }
    /^\|/ { t++; print; next }
    t && !done { flush() }
    { print }
    END { if (!done) flush() }' > "$1.tmp" && mv "$1.tmp" "$1"
}

# ---- 1.5.0: profiles and the effective value of a setting ----
PROFILES="$PKG/profiles"
# profile_list -> the profiles this main harness ships, one per line.
profile_list() { local d; for d in "$PROFILES"/*/; do [ -f "${d}profile.sh" ] && basename "$d"; done; }
profile_names() { local l; l="$(profile_list | tr '\n' ' ')"; l="${l% }"; printf '%s' "${l:-none}"; }
# profile_ok <name> -> true for a shipped profile (exact letter case, also on Windows).
profile_ok() { case "$1" in ""|*[!A-Za-z0-9-]*) return 1;; esac; profile_list | grep -Fxq -- "$1"; }
# cfg_value <config file> <KEY> -> the value the harness would see (the last assignment wins), or
# nothing. Evaluated like the project's own lib.sh does, in a subshell; wildcards stay as written.
cfg_value() { (
  set +u; set -f; unset "$2"
  eval "$(tr -d '\r' 2>/dev/null < "$1")" </dev/null >/dev/null 2>&1
  printf '%s' "${!2}"
) }
# version_lt <a> <b> -> true when version a is older than b.
version_lt() {
  awk -v a="$1" -v b="$2" 'BEGIN { split(a, x, "."); split(b, y, ".")
    for (i = 1; i <= 3; i++) if (x[i] + 0 != y[i] + 0) exit !(x[i] + 0 < y[i] + 0); exit 1 }'
}
# role_always <role file> -> true when its front matter says "required: always".
role_always() {
  [ -f "$1" ] && tr -d '\r' < "$1" | awk 'NR == 1 && $0 != "---" { exit } NR > 1 && /^---/ { exit }
    /^required:[ \t]*"?always"?[ \t]*$/ { f = 1 } END { exit !f }'
}

# main_link -> harness/.main holds this main harness's path, so the project can see a newer
# package (init.sh prints UPGRADE AVAILABLE). Machine-local; git-ignored.
main_link() { ( cd "$MAIN_DIR" && { pwd -W 2>/dev/null || pwd; } ) > "$H/.main"; }
