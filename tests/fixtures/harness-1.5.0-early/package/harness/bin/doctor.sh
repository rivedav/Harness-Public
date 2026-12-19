#!/usr/bin/env bash
# harness/bin/doctor.sh — are the harness and its documents in good shape? Read-only.
#   doctor.sh     exit 0 = no problems (warnings allowed), exit 1 = problems to fix
# Checks: required files, broken links in the docs, documents not listed in docs/index.md,
# templates not filled in, docs left unchanged for many finished features, catalog entries
# not decided, roles and skills without name/description or index row, open questions, lesson due, a feature over its time budget, test command set.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
HX_NO_HEARTBEAT=1
P=0; W=0
problem() { echo "PROBLEM  $1"; P=$(( P + 1 )); }
warning() { echo "WARNING  $1"; W=$(( W + 1 )); }
D="$HARNESS_DIR/docs"

for f in config.sh features.json progress/current.md progress/history.md memory/lessons.md docs/index.md docs/architecture.md; do
  [ -f "$HARNESS_DIR/$f" ] || problem "missing harness/$f"
done
[ -f "$PROJECT_DIR/AGENTS.md" ] || problem "missing AGENTS.md in the project root"
msg="$(features_valid)" || problem "$msg"
[ -n "$TEST_COMMAND" ] || warning "TEST_COMMAND is not set in harness/config.sh; no feature can be done"
# Settings that the scripts read as numbers or fixed words (team mode).
for v in PARALLEL AGENTS_AT_ONCE MIN_PARALLEL_FANOUT TESTS_AT_ONCE TEST_WAIT SERIAL_WAIT; do
  eval "x=\${$v:-}"; lo=1; case "$v" in *_WAIT) lo=0;; esac
  case "$x" in ""|*[!0-9]*) problem "$v in harness/config.sh must be a whole number (it is '$x')";; *) [ "$x" -ge "$lo" ] || problem "$v in harness/config.sh must be at least $lo (it is $x)";; esac
done
if [ "$PARALLEL" -gt 1 ] 2>/dev/null && [ "$AGENTS_AT_ONCE" -le "$PARALLEL" ] 2>/dev/null; then
  warning "AGENTS_AT_ONCE ($AGENTS_AT_ONCE) in harness/config.sh is not above PARALLEL ($PARALLEL): reviewers and scouts wait behind the builders (12 is a good value for PARALLEL=5)"
fi
case "$DECIDE" in user|advisor) ;; *) problem "DECIDE in harness/config.sh must be \"user\" or \"advisor\" (it is '$DECIDE')";; esac
nr=0
for r in $MODEL_LADDER; do
  nr=$(( nr + 1 )); m="${r%%:*}"; e=""; case "$r" in *:*) e="${r#*:}";; esac
  { model_ok "$m" && effort_ok "$e"; } || problem "MODEL_LADDER in harness/config.sh: rung '$r' is not model:effort (model sonnet, opus, haiku, fable, inherit or a claude-* id; effort low, medium, high, xhigh, max or empty)"
done
[ "$nr" -gt 0 ] || problem "MODEL_LADDER in harness/config.sh is empty (default: \"haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh\")"
set -f   # these settings hold patterns such as *.md: do not expand them here
in_shared() { case " ${SHARED//[,$'\t\n']/ } " in *" $1 "*) return 0;; esac; return 1; }
for v in SHARED SHARED_FILES HIGH_RISK DOC_PATHS; do
  eval "es=\$$v"; [ "$v" = DOC_PATHS ] || es="${es//,/ }"
  for e in $es; do
    [ "$v" = SHARED_FILES ] && in_shared "$e" && continue   # lib.sh added it from SHARED: reported there
    case "$e" in /*|[A-Za-z]:*|..|../*|*/../*|*/..) problem "$v in harness/config.sh takes paths inside the project; '$e' is not one"; continue;; esac
    case "$e" in */|*[*?[]*) continue;; esac
    # Without the / a name matches only a file of that name: the folder's files would be missed.
    [ -d "$PROJECT_DIR/$e" ] && problem "$v in harness/config.sh: '$e' is a folder; write '$e/' (a folder ends in /)"
  done
done
for e in ${SERIAL_RESOURCES//,/ }; do
  v=SERIAL_RESOURCES; in_shared "$e" && v="SHARED (read as SERIAL_RESOURCES)"
  case "$e" in
    */*|*.*) problem "$v in harness/config.sh: '$e' looks like a path; move it to SHARED_FILES (SERIAL_RESOURCES takes names such as test-db)";;
    *[!A-Za-z0-9_-]*) problem "$v in harness/config.sh: '$e' may only have letters, digits, - and _ (it names a lock folder)";;
  esac
done
set +f
[ -n "$DOC_PATHS" ] || warning "DOC_PATHS in harness/config.sh is empty: batch.sh close can commit no documentation"

# Links inside the docs: [text](relative/path) must point to a file that exists.
for f in $(cd "$D" 2>/dev/null && find . -name '*.md' | sed 's|^\./||'); do
  dir="$(dirname "$D/$f")"
  tr -d '\r' < "$D/$f" | grep -oE '\]\([^)#[:space:]]+' | sed 's/^](//' | while IFS= read -r t; do
    case "$t" in http:*|https:*|mailto:*) continue;; esac
    [ -e "$dir/$t" ] || echo "PROBLEM  harness/docs/$f links to $t, which does not exist"
  done
done > "$HARNESS_DIR/progress/.doctor.tmp"
n="$(wc -l < "$HARNESS_DIR/progress/.doctor.tmp" | tr -d ' ')"
cat "$HARNESS_DIR/progress/.doctor.tmp"; rm -f "$HARNESS_DIR/progress/.doctor.tmp"; P=$(( P + n ))

# Every document should be listed in docs/index.md, so the AI can find it.
if [ -f "$D/index.md" ]; then
  for f in $(cd "$D" && ls *.md 2>/dev/null); do
    [ "$f" = "index.md" ] && continue
    tr -d '\r' < "$D/index.md" | grep -qF "$f" || warning "harness/docs/$f is not listed in harness/docs/index.md; add a row for it"
  done
  [ -d "$D/specs" ] && { tr -d '\r' < "$D/index.md" | grep -qF "specs/" || warning "harness/docs/specs/ is not listed in harness/docs/index.md; add a row for it"; }
fi

# Templates still unfilled.
for f in $(cd "$D" 2>/dev/null && ls *.md 2>/dev/null); do
  tr -d '\r' < "$D/$f" | grep -q '^(Template\.' && warning "harness/docs/$f is still the template (fill it in, then delete its (Template. line)"
done

# Docs left unchanged while features were finished.
if git_ok && [ -f "$SCORES" ]; then
  last="$(git -C "$PROJECT_DIR" log -1 --format=%cs -- harness/docs ':(exclude)harness/docs/requirements.md' 2>/dev/null)"
  if [ -n "$last" ]; then
    since="$(tr -d '\r' < "$SCORES" | awk -F '\t' -v d="$last" '$2 == "done" && $1 > d' | wc -l | tr -d ' ')"
    [ "$since" -ge "$DOC_STALE_AFTER" ] && warning "$since feature(s) finished since the docs last changed ($last). Check architecture, infrastructure and design still match the code."
  fi
fi

# Roles (the sub-agents) and skills: front matter, index rows, no TODO left, no overlap.
TMPD="$HARNESS_DIR/progress/.doctor.tmp"
fmv() { sed -n "s/^$1:[[:space:]]*//p" "$TMPD" | head -n 1; }  # front matter value from $TMPD
yaml_ok() { case "$1" in *": "*|*" #"*) return 1;; esac; return 0; }
R="$HARNESS_DIR/roles"
for f in $(cd "$R" 2>/dev/null && ls *.md 2>/dev/null); do
  case "$f" in index.md|_template.md) continue;; esac
  n="${f%.md}"
  head -n 12 "$R/$f" | tr -d '\r' > "$TMPD"
  if [ "$(head -n 1 "$TMPD")" != "---" ]; then
    warning "harness/roles/$f has no front matter; add name: and description: (bash harness/bin/role.sh add, or see roles/_template.md)"
  else
    nm="$(fmv name)"; ds="$(fmv description)"
    [ "$nm" = "$n" ] || warning "harness/roles/$f: name: should be '$n'"
    rm_="$(fmv model)"; [ -z "$rm_" ] || model_ok "$rm_" || warning "harness/roles/$f: model: $rm_ is not sonnet, opus, haiku, fable, inherit or a claude-* id"
    rq="$(fmv required)"; case "$rq" in ""|always|release) ;; *) warning "harness/roles/$f: required: may only be 'always' or 'release' (or left out)";; esac
    [ "${#ds}" -ge 40 ] || warning "harness/roles/$f: description: missing or too short; say what it does, what it never does, and when to use it"
    yaml_ok "$ds" || warning "harness/roles/$f: description: contains ': ' or ' #', which breaks YAML; use a dash or a comma"
    a="$PROJECT_DIR/.claude/agents/$f"
    if [ -f "$a" ]; then
      head -n 12 "$a" | tr -d '\r' > "$TMPD"
      [ "$(fmv name)" = "$n" ] && [ "$(fmv description)" = "$ds" ] || warning ".claude/agents/$f: name and description must equal those in harness/roles/$f"
      [ "$(fmv model)" = "$(stub_model "$n")" ] || warning ".claude/agents/$f: model is '$(fmv model)', expected '$(stub_model "$n")' (run: bash harness/bin/role.sh subagent $n)"
    fi
  fi
  tr -d '\r' < "$R/$f" | grep -qE '^\(Template\.|^description: One to three sentences|TODO( -|:)|^1\. \.\.\.$' \
    && warning "harness/roles/$f still has template text or a TODO; fill in every part"
  [ -f "$R/index.md" ] && { tr -d '\r' < "$R/index.md" | grep -qF "\`$f\`" || warning "harness/roles/$f is not listed in harness/roles/index.md"; }
done

S="$HARNESS_DIR/skills"; : > "$TMPD.names"
for f in $(cd "$S" 2>/dev/null && find . -path ./global -prune -o -name SKILL.md -type f -print | sed 's|^\./||'); do
  d="$(dirname "$f")"
  head -n 12 "$S/$f" | tr -d '\r' > "$TMPD"
  nm="$(fmv name)"; ds="$(fmv description)"
  if [ "$(head -n 1 "$TMPD")" != "---" ] || [ -z "$nm" ] || [ -z "$ds" ]; then
    warning "harness/skills/$f needs front matter with name: and description:"
  else
    [ "$nm" = "$(basename "$d")" ] || warning "harness/skills/$f: name: should be '$(basename "$d")' (the folder name)"
    yaml_ok "$ds" || warning "harness/skills/$f: description: contains ': ' or ' #', which breaks YAML; use a dash or a comma"
    printf '%s\n' "$nm" >> "$TMPD.names"
  fi
  tr -d '\r' < "$S/$f" | grep -qE 'TODO( -|:)' && warning "harness/skills/$f still has a TODO; fill it in"
  [ -d "$S/global/$(basename "$d")" ] && warning "harness/skills/$d has the same name as a global skill; the project's version wins here (rename one if they do different jobs)"
  [ -f "$S/index.md" ] && { tr -d '\r' < "$S/index.md" | grep -qF "$d/" || warning "harness/skills/$f is not listed in harness/skills/index.md"; }
  [ -f "$S/$d/SKILL.proposed.md" ] && warning "harness/skills/$d/SKILL.proposed.md is waiting: apply it with skills.sh (plan, then apply --yes) or delete it"
done
for dup in $(sort "$TMPD.names" | uniq -d); do warning "two project skills are both named '$dup'; merge them or rename one"; done
if [ -f "$S/index.md" ]; then
  tr -d '\r' < "$S/index.md" | awk -F '|' '/^\|/ { t++; if (t > 2) { g = tolower($4); gsub(/[^a-z0-9]+/, " ", g); gsub(/^ +| +$/, "", g); if (g != "") print g "\t" $2 } next } t { exit }' \
    | sort | awk -F '\t' '$1 == p { print pn "and" $2 } { p = $1; pn = $2 }' \
    | while IFS= read -r pair; do warning "skills with the same trigger:$pair; merge them or make the triggers distinct"; done
fi
rm -f "$TMPD" "$TMPD.names"
rm -f "$HARNESS_DIR/progress/.doctor.tmp"

# Open items that need someone.
for id in $(waiting_ids); do warning "$id waits on the user: $(question_text "$id")"; done
due="$(lesson_due)"; [ -n "$due" ] && warning "a lesson is due ($due)"
for cid in $(in_progress_ids); do
  h="$(over_budget "$cid")"
  [ -n "$h" ] && warning "$cid started $h hour(s) ago, over the budget of $FEATURE_BUDGET_HOURS"
  # A feature started with its own worktree has current_<id>.md; a solo one in the main folder has none.
  if [ "$PARALLEL" -gt 1 ] 2>/dev/null && ! has_wt "$cid" && [ -f "$HARNESS_DIR/progress/current_$cid.md" ]; then warning "$cid is in progress without its worktree ($(wt_dir "$cid") missing)"; fi
done
commit_as_ok || warning "COMMIT_AS in harness/config.sh is not \"Name <email>\"; the harness commits with plain git until it is fixed"
np="$(bash "$HARNESS_DIR/bin/catalog.sh" pending 2>/dev/null | grep -c '^- R' || true)"
[ "$np" -gt 0 ] && warning "$np global catalog requirement(s) not yet adopted or skipped here (bash harness/bin/catalog.sh pending)"

echo
echo "Doctor: $P problem(s), $W warning(s)."
[ "$P" -eq 0 ]
