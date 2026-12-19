#!/usr/bin/env bash
# harness/bin/role.sh — the roles (sub-agents) of this project.
#   role.sh                 list the roles and their descriptions
#   role.sh add <name> "<description>" "<trigger>" [--skill <skill>] [--writes-code] [--no-subagent] [--always] [--model M]
#   role.sh subagent <role> ... | --all   (re)write the Claude Code sub-agent files (model from the role, or ARBITER_MODEL)
#
# add writes, in one step: harness/roles/<name>.md (from _template.md, with the name,
# description, trigger, report file and hand-back filled in), its row in roles/index.md,
# with --skill a skill skeleton and its row in skills/index.md (unless the skill exists), and,
# in Claude Code or when the project has a .claude/ folder, the sub-agent file
# .claude/agents/<name>.md with the same name and description (--no-subagent skips it).
# A new role is read-only (it reports, never changes code) unless --writes-code is given.
# --always: required for every feature (feature.sh done refuses without its PASS report);
# otherwise the leader names it per feature with feature.sh roles <id> <role>.
# What is left for the AI: the TODO lines (purpose, steps); doctor.sh warns until they are filled.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)
die() { echo "role.sh: $1" >&2; exit 1; }
R="$HARNESS_DIR/roles"; S="$HARNESS_DIR/skills"
fm() { tr -d '\r' < "$1" | awk -v k="$2" 'NR == 1 && $0 == "---" { f = 1; next } f && $0 == "---" { exit } f && index($0, k ":") == 1 { sub("^" k ":[ ]*", ""); print; exit }'; }

check_text() { # <what> <text> <min length> <hint>
  case "$2" in *"
"*) die "the $1 must be one line";; esac
  [ "${#2}" -ge "$3" ] || die "the $1 is too short (at least $3 characters): $4"
  case "$2" in *": "*|*" #"*|*"|"*) die "the $1 must not contain ': ', ' #' or '|' (they break the YAML front matter or the index table); use a dash or a comma";; esac
  case "$2" in \"*|\'*|\>*|\|*|-*|\[*|\{*|\&*|\**|\!*|%*|@*|\`*) die "the $1 must not start with a quote or a YAML symbol";; esac
}

cmd="${1:-list}"; [ $# -gt 0 ] && shift
case "$cmd" in
  list)
    for f in "$R"/*.md; do
      b="$(basename "$f")"; case "$b" in index.md|_template.md) continue;; esac
      printf '%-20s %s\n' "${b%.md}" "$(fm "$f" description)"
    done
    ;;
  add)
    [ $# -ge 3 ] || die 'usage: role.sh add <name> "<description>" "<trigger>" [--skill <skill>] [--writes-code] [--no-subagent] [--always] [--model M]'
    NAME="$1"; DESC="$2"; TRIG="$3"; shift 3
    SKILL=""; WRITES="no"; SUB="auto"; ALWAYS="no"; MODEL=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --skill) SKILL="${2:-}"; [ -n "$SKILL" ] || die "--skill needs a name"; shift 2;;
        --writes-code) WRITES="yes"; shift;;
        --no-subagent) SUB="no"; shift;;
        --always) ALWAYS="yes"; shift;;
        --model) MODEL="${2:-}"; model_ok "$MODEL" || die "--model: sonnet, opus, haiku, fable, inherit or a claude-* id"; shift 2;;
        *) die "unknown option $1";;
      esac
    done
    printf '%s' "$NAME" | grep -qE '^[a-z][a-z0-9]*(-[a-z0-9]+)*$' || die "name '$NAME': use lowercase letters, digits and single hyphens (for example security-reviewer)"
    case "$NAME" in leader|implementer|reviewer|arbiter|scout|documenter|index|template|role-name) die "'$NAME' is reserved (a core role or harness file)";; esac
    [ -e "$R/$NAME.md" ] && die "harness/roles/$NAME.md already exists; edit it instead"
    [ -f "$R/_template.md" ] || die "harness/roles/_template.md is missing (upgrade the harness)"
    check_text description "$DESC" 40 "say what it does, what it never does, and when to use it"
    check_text trigger "$TRIG" 10 "say which features, and when (for example: features that change the UI)"
    if [ -n "$SKILL" ]; then
      printf '%s' "$SKILL" | grep -qE '^[a-z][a-z0-9]*(-[a-z0-9]+)*$' || die "skill '$SKILL': use lowercase letters, digits and single hyphens"
      [ "$SKILL" = "global" ] && die "'global' is reserved"
    fi
    if [ "$SUB" = "auto" ]; then
      if [ "${CLAUDECODE:-}" = "1" ] || [ -d "$PROJECT_DIR/.claude" ]; then SUB="yes"; else SUB="no"; fi
    fi
    [ "$SUB" = "yes" ] && [ -e "$PROJECT_DIR/.claude/agents/$NAME.md" ] && die ".claude/agents/$NAME.md already exists; remove it or pass --no-subagent"

    REPORT="harness/progress/${NAME}_<id>.md"
    if [ "$WRITES" = "yes" ]; then
      MAY="Change the code, tests and documents this job needs; run the test command and \`feature.sh check\`."
      MAYNOT="Review or approve its own work; run \`feature.sh review\` or \`done\`; edit harness state files."
    else
      MAY="Read anything in the project; run the test command and read-only tools."
      MAYNOT="Change code, tests or documents; run \`feature.sh review\` or \`done\`; edit harness state files."
    fi
    SKSTEP=""; [ -n "$SKILL" ] && SKSTEP="Read \`harness/skills/$SKILL/SKILL.md\` and follow it."
    tr -d '\r' < "$R/_template.md" | NAME="$NAME" DESC="$DESC" TRIG="$TRIG" REPORT="$REPORT" MAY="$MAY" MAYNOT="$MAYNOT" SKSTEP="$SKSTEP" ALWAYS="$ALWAYS" MODEL="$MODEL" ACCESS="$( [ "$WRITES" = yes ] && echo writes-code || echo read-only)" awk '
      BEGIN { n = ENVIRON["NAME"] }
      /^name: / && !nm { print "name: " n; nm = 1; next }
      /^description: / && !ds { print "description: " ENVIRON["DESC"]; ds = 1; if (ENVIRON["ALWAYS"] == "yes") print "required: always"; print "access: " ENVIRON["ACCESS"]; if (ENVIRON["MODEL"] != "") print "model: " ENVIRON["MODEL"]; next }
      /^# Role: / { print "# Role: " n; next }
      /^\(Template\./ { skip = 1 }
      skip { if ($0 ~ /\)$/) { skip = 0; getline; if ($0 != "") print } ; next }
      /^\| \*\*Used when\*\* \|/ { print "| **Used when** | " ENVIRON["TRIG"] " |"; next }
      /^\| \*\*Produces\*\* \|/ { print "| **Produces** | Its report `" ENVIRON["REPORT"] "`: findings, then `Verdict: PASS` or `Verdict: FINDINGS (n)`. |"; next }
      /^\| \*\*May\*\* \|/ { print "| **May** | " ENVIRON["MAY"] " |"; next }
      /^\| \*\*May not\*\* \|/ { print "| **May not** | " ENVIRON["MAYNOT"] " |"; next }
      /^\| \*\*Done when\*\* \|/ { print "| **Done when** | Its report exists with a verdict line. |"; next }
      /^\| \*\*Hands back to\*\* \|/ { print "| **Hands back to** | The leader, through its report; the reviewer reads it before the verdict (an open finding is a REJECT). |"; next }
      /^1\. TODO: the steps, in order\.$/ {
        i = 1
        if (ENVIRON["SKSTEP"] != "") print i++ ". " ENVIRON["SKSTEP"]
        print i++ ". TODO: what to check or do for the feature, step by step."
        print i ". Write `" ENVIRON["REPORT"] "`: each finding with file:line, then the verdict line. Hand back to the leader."
        next
      }
      { print }' > "$R/$NAME.md"
    WROTE="harness/roles/$NAME.md"

    printf '| %s | `%s.md` | %s | %s | No |\n' "$NAME" "$NAME" "$DESC" "$TRIG" > "$R/.row.tmp"
    if [ -f "$R/index.md" ]; then
      awk -v rf="$R/.row.tmp" '/^\|/ { t++; print; next } t && !d { while ((getline l < rf) > 0) print l; d = 1 } { print } END { if (!d) while ((getline l < rf) > 0) print l }' "$R/index.md" | tr -d '\r' > "$R/index.md.tmp" && mv "$R/index.md.tmp" "$R/index.md"
    fi
    rm -f "$R/.row.tmp"
    WROTE="$WROTE
harness/roles/index.md (row added)"

    if [ -n "$SKILL" ] && [ ! -f "$S/$SKILL/SKILL.md" ]; then
      mkdir -p "$S/$SKILL"
      cat > "$S/$SKILL/SKILL.md" <<SK
---
name: $SKILL
description: TODO - the know-how the $NAME role uses. Say what it covers and when to use it.
---

# $SKILL

TODO: the checklist, standards or commands for this job. Keep it short; link to longer
documents in harness/docs/ instead of copying them.
SK
      printf '| %s | project | Acting as the %s role | `harness/skills/%s/SKILL.md` |\n' "$SKILL" "$NAME" "$SKILL" > "$S/.row.tmp"
      [ -f "$S/index.md" ] && awk -v rf="$S/.row.tmp" '/^\|/ { t++; print; next } t && !d { while ((getline l < rf) > 0) print l; d = 1 } { print } END { if (!d) while ((getline l < rf) > 0) print l }' "$S/index.md" | tr -d '\r' > "$S/index.md.tmp" && mv "$S/index.md.tmp" "$S/index.md"
      rm -f "$S/.row.tmp"
      WROTE="$WROTE
harness/skills/$SKILL/SKILL.md (skeleton)
harness/skills/index.md (row added)"
    fi

    if [ "$SUB" = "yes" ]; then
      write_stub "$NAME"
      WROTE="$WROTE
.claude/agents/$NAME.md (Claude Code sub-agent, same name and description)"
    fi

    log_event role "add $NAME"
    echo "Added role $NAME. Files written:"
    printf '%s\n' "$WROTE" | sed 's/^/  /'
    echo "Next: replace every TODO in those files (purpose, receives, steps; the skill's text),"
    echo "then run: bash harness/bin/doctor.sh   (it warns until no TODO is left)."
    git -C "$PROJECT_DIR" status --short -- harness/roles harness/skills .claude/agents 2>/dev/null | sed 's/^/  git: /'
    echo "Nothing was committed. Review the files, then commit them yourself."
    ;;
  subagent)
    # (Re)write Claude Code sub-agent files from the role files: subagent <role> ... | --all
    [ $# -ge 1 ] || die "usage: role.sh subagent <role> ... | --all"
    ALL="no"
    if [ "$1" = "--all" ]; then ALL="yes"; set -- $(for f in "$R"/*.md; do b="$(basename "$f" .md)"; case "$b" in index|_template|leader) ;; *) echo "$b";; esac; done); fi
    model_ok "${ARBITER_MODEL:-inherit}" || die "ARBITER_MODEL in harness/config.sh: sonnet, opus, haiku, fable, inherit or a claude-* id"
    effort_ok "${ARBITER_EFFORT:-}" || die "ARBITER_EFFORT in harness/config.sh: low, medium, high, xhigh or max (or empty)"
    for r in "$@"; do
      [ "$r" = "leader" ] && die "the leader is the main session, not a sub-agent"
      [ -f "$R/$r.md" ] || die "no role $r"
      m="$(role_field "$r" model)"; [ -z "$m" ] || model_ok "$m" || die "harness/roles/$r.md: model: $m is not a Claude Code model value"
      s_="$PROJECT_DIR/.claude/agents/$r.md"
      if [ "$ALL" = "yes" ] && [ -f "$s_" ] && ! grep -q "Generated by harness/bin/role.sh" "$s_"; then echo "  .claude/agents/$r.md  kept (written by hand; refresh it with: role.sh subagent $r)"; continue; fi
      write_stub "$r"; m="$(stub_model "$r")"; echo "  .claude/agents/$r.md  (model: ${m:-session default})"
    done
    log_event role "subagent $*"
    echo "Claude Code picks these up within seconds. In Claude Code, start a role by its sub-agent name and pass no model, so the model set here is used."
    ;;
  *) die "unknown command '$cmd' (list | add | subagent)";;
esac
