#!/usr/bin/env bash
# harness/bin/skills.sh — find and settle overlapping or contradicting project skills.
# The AI proposes, the user approves, this script applies (the same pattern as curate.sh).
#
#   skills.sh                 list the skills, the likely overlaps and the proposal format
#   skills.sh plan            check harness/memory/skills-curate.md and show what would change
#   skills.sh apply --yes     apply it (then the proposals file is archived)
#
# Proposals (harness/memory/skills-curate.md), one per line; # lines and blank lines ignored:
#   DROP    <skill> | why it is not needed
#   TRIGGER <skill> | the new, narrower trigger text for skills/index.md
#   REWRITE <skill> | why          (new text in harness/skills/<skill>/SKILL.proposed.md)
#   MERGE   <keep> <other> ... | why   (merged text in harness/skills/<keep>/SKILL.proposed.md;
#                                       the others are retired)
# Retired skills move to harness/memory/retired-skills/; nothing is deleted. Global skills
# (harness/skills/global/) and skills the harness ships are never dropped here.
set -u
case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/lib.sh";; *) . ./lib.sh;; esac   # no process start before lib.sh (1.7.0)
die() { echo "skills.sh: $1" >&2; exit 1; }
oneline() { printf '%s' "$1" | tr '\n\r\t' '   ' | sed -e 's/^ *//' -e 's/ *$//'; }
S="$HARNESS_DIR/skills"; IDX="$S/index.md"
RET="$HARNESS_DIR/memory/retired-skills"
PROPOSALS="$HARNESS_DIR/memory/skills-curate.md"
MODE="show"; YES="no"
for a in "$@"; do case "$a" in plan|apply) MODE="$a";; --yes) YES="yes";; *) die "unknown argument $a (plan | apply --yes)";; esac; done

fm() { tr -d '\r' < "$1" 2>/dev/null | awk -v k="$2" 'NR == 1 && $0 == "---" { f = 1; next } f && $0 == "---" { exit } f && index($0, k ":") == 1 { sub("^" k ":[ ]*", ""); print; exit }'; }
trigger_of() { [ -f "$IDX" ] && tr -d '\r' < "$IDX" | awk -F '|' -v n="$1" '{ k = $2; gsub(/^ +| +$/, "", k) } k == n { t = $4; gsub(/^ +| +$/, "", t); print t; exit }'; }
project_skills() { for d in "$S"/*/; do b="$(basename "$d")"; [ "$b" = "global" ] && continue; [ -f "$d/SKILL.md" ] && echo "$b"; done; }
seeded() { [ -f "$HARNESS_DIR/.seeded" ] && tr -d '\r' < "$HARNESS_DIR/.seeded" | cut -f1 | grep -qxF "skills/$1/SKILL.md"; }
# Lines that weaken the harness's gates. A skill must not contain them (INSTALL.md section T).
WEAKEN='skip(ping)? (the )?(tests?|review|reviewer|checks?|gates?)|--no-verify|--allow-dirty|--force-active|--known-red|REQUIRE_[A-Z]+=.?no|(disable|bypass|ignore|turn off) (the )?(tests?|review|reviewer|gates?|hooks?|lint|security)'
# A line that forbids it ("never skip the tests", "do not use --no-verify") is a good rule, not a weakening.
NEGATED='(never|not|n.t|no|cannot|must not|forbid(den)?|refuse)[[:space:]]+([a-z]+[[:space:]]+){0,3}(skip|use|pass|run with|disable|bypass|ignore|turn off|set)'
weakening() { tr -d "\r" < "$1" | grep -niE "$WEAKEN" | grep -viE "$NEGATED"; }

if [ "$MODE" = "show" ]; then
  echo "== Skills (project; global ones are read-only here) =="
  { for n in $(project_skills); do printf 'project\t%s\t%s\t%s\n' "$n" "$(fm "$S/$n/SKILL.md" description)" "$(trigger_of "$n")"; done
    for d in "$S"/global/*/; do [ -f "$d/SKILL.md" ] || continue; n="$(basename "$d")"; printf 'global\t%s\t%s\t%s\n' "$n" "$(fm "$d/SKILL.md" description)" "$(trigger_of "$n")"; done
  } > "$S/.list.tmp"
  awk -F '\t' '{ printf "  %-7s %-22s %s\n           trigger: %s\n", $1, $2, substr($3, 1, 90), ($4 == "" ? "(no index row)" : $4) }' "$S/.list.tmp"
  echo
  echo "== Likely overlaps (shared words in description and trigger) =="
  awk -F '\t' '
    { n[NR] = $2; s = tolower($3 " " $4); gsub(/[^a-z0-9 ]/, " ", s); c = split(s, w, " ")
      for (i = 1; i <= c; i++) if (length(w[i]) >= 4 && !(w[i] in stop)) { set[NR, w[i]] = 1; words[NR] = words[NR] " " w[i] } }
    BEGIN { split("when with that this from into used uses only each every feature features project skill skills before after then what which they your them have does like", sw, " "); for (i in sw) stop[sw[i]] = 1 }
    END { for (a = 1; a <= NR; a++) for (b = a + 1; b <= NR; b++) {
            inter = 0; uni = 0; delete seen
            ca = split(words[a], wa, " "); for (i = 1; i <= ca; i++) if (!(wa[i] in seen)) { seen[wa[i]] = 1; uni++; if ((b, wa[i]) in set) inter++ }
            cb = split(words[b], wb, " "); for (i = 1; i <= cb; i++) if (!(wb[i] in seen)) { seen[wb[i]] = 1; uni++ }
            if (uni > 0 && inter / uni >= 0.3) { printf "  %s + %s  (%d%% shared words)\n", n[a], n[b], 100 * inter / uni; f = 1 } }
          if (!f) print "  (none by shared words; still read skills whose jobs sound alike)" }' "$S/.list.tmp"
  rm -f "$S/.list.tmp"
  echo
  echo "== Lines that weaken the gates (must be removed) =="
  hits="$(for n in $(project_skills); do weakening "$S/$n/SKILL.md" | sed "s|^|  harness/skills/$n/SKILL.md:|"; done)"
  if [ -n "$hits" ]; then printf '%s\n' "$hits"; else echo "  (none)"; fi
  cat <<EOF

To settle them: read each pair, then write proposals in harness/memory/skills-curate.md:
  DROP    <skill> | why it is not needed
  TRIGGER <skill> | a narrower trigger, so two skills stop loading for the same task
  REWRITE <skill> | why        (put the new text in harness/skills/<skill>/SKILL.proposed.md)
  MERGE   <keep> <other> | why (put the merged text in harness/skills/<keep>/SKILL.proposed.md)
Resolve a contradiction by keeping the stricter security or quality rule, the narrower trigger
and the shorter text; the harness rules, verification.md and conventions.md win over any skill.
Then: skills.sh plan, show it to the user, and only after they agree: skills.sh apply --yes
EOF
  exit 0
fi

[ -f "$PROPOSALS" ] || die "no proposals file at harness/memory/skills-curate.md (run skills.sh with no arguments for the format)"

# ---- check every proposal before anything changes ----
ACTIONS=""; USED=" "; ERR=""
while IFS= read -r raw; do
  line="$(printf '%s' "$raw" | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
  case "$line" in ''|'#'*) continue;; esac
  head="${line%% | *}"; text="${line#* | }"
  [ "$head" != "$line" ] || { ERR="$ERR\n  no ' | ' separator: $line"; continue; }
  text="$(oneline "$text")"; [ -n "$text" ] || { ERR="$ERR\n  empty reason or text: $line"; continue; }
  verb="$(printf '%s' "$head" | awk '{ print toupper($1) }')"
  names="$(printf '%s' "$head" | awk '{ for (i = 2; i <= NF; i++) printf "%s ", $i }')"
  count=0; first=""
  for n in $names; do
    count=$(( count + 1 )); [ -n "$first" ] || first="$n"
    [ "$n" = "global" ] || [ -d "$S/global/$n" ] && [ ! -f "$S/$n/SKILL.md" ] && { ERR="$ERR\n  $n is a global skill: change it in the main harness (brain/skills), then sync"; continue; }
    [ -f "$S/$n/SKILL.md" ] || { ERR="$ERR\n  no project skill $n"; continue; }
    case "$USED" in *" $n "*) ERR="$ERR\n  $n is used in more than one proposal";; esac
    USED="$USED$n "
  done
  case "$verb" in
    DROP|TRIGGER|REWRITE) [ "$count" -eq 1 ] || ERR="$ERR\n  $verb takes exactly one skill: $line";;
    MERGE) [ "$count" -ge 2 ] || ERR="$ERR\n  MERGE takes the skill to keep and one or more others: $line";;
    *) ERR="$ERR\n  unknown verb $verb (DROP, TRIGGER, REWRITE, MERGE): $line"; continue;;
  esac
  # Skills the harness ships come back on upgrade: rewrite them, do not drop them.
  gone="$names"; [ "$verb" = "MERGE" ] && gone="${names#"$first "}"; [ "$verb" = "DROP" ] || [ "$verb" = "MERGE" ] || gone=""
  for n in $gone; do seeded "$n" && ERR="$ERR\n  $n ships with the harness and would come back on upgrade: REWRITE it instead"; done
  for n in $gone; do for rf in "$HARNESS_DIR"/roles/*.md; do [ -f "$rf" ] && tr -d "\r" < "$rf" | grep -qF "skills/$n/" && ERR="$ERR\n  harness/roles/$(basename "$rf") uses skill $n: change that role first (or keep the skill)"; done; done
  if [ "$verb" = "TRIGGER" ]; then
    [ -n "$(trigger_of "$first")" ] || ERR="$ERR\n  $first has no row in harness/skills/index.md"
    case "$text" in *"|"*) ERR="$ERR\n  a trigger cannot contain |: $text";; esac
    [ ${#text} -ge 10 ] || ERR="$ERR\n  trigger too short; say which tasks, and when: $text"
  fi
  if [ "$verb" = "REWRITE" ] || [ "$verb" = "MERGE" ]; then
    p="$S/$first/SKILL.proposed.md"
    if [ ! -f "$p" ]; then ERR="$ERR\n  $verb $first needs the new text in harness/skills/$first/SKILL.proposed.md"
    else
      [ "$(fm "$p" name)" = "$first" ] || ERR="$ERR\n  harness/skills/$first/SKILL.proposed.md: front matter name: must be $first"
      ds="$(fm "$p" description)"
      [ ${#ds} -ge 20 ] || ERR="$ERR\n  harness/skills/$first/SKILL.proposed.md: description: missing or too short"
      case "$ds" in *": "*|*" #"*) ERR="$ERR\n  harness/skills/$first/SKILL.proposed.md: description: contains ': ' or ' #' (breaks YAML)";; esac
      tr -d '\r' < "$p" | grep -qE 'TODO( -|:)' && ERR="$ERR\n  harness/skills/$first/SKILL.proposed.md still has a TODO"
      w="$(weakening "$p" | head -n 3)"
      [ -z "$w" ] || ERR="$ERR\n  harness/skills/$first/SKILL.proposed.md weakens the gates (not allowed in a skill):\n$(printf '%s\n' "$w" | sed 's/^/      /')"
      cmp -s <(tr -d '\r' < "$p") <(tr -d '\r' < "$S/$first/SKILL.md") && ERR="$ERR\n  harness/skills/$first/SKILL.proposed.md is the same as SKILL.md"
    fi
  fi
  ACTIONS="$ACTIONS$verb	$names	$text
"
done < "$PROPOSALS"
[ -z "$ERR" ] || { printf 'Nothing changed. Fix these in harness/memory/skills-curate.md:%b\n' "$ERR" >&2; exit 1; }
[ -n "$ACTIONS" ] || die "the proposals file has no proposals"

echo "Plan for harness/skills/:"
printf '%s' "$ACTIONS" | while IFS="$(printf '\t')" read -r verb names text; do
  set -- $names
  case "$verb" in
    DROP)    echo "  retire   $1 (folder to memory/retired-skills/, index row removed) — $text";;
    TRIGGER) echo "  trigger  $1: \"$(trigger_of "$1")\" -> \"$text\"";;
    REWRITE) echo "  rewrite  $1 from SKILL.proposed.md ($(tr -d '\r' < "$S/$1/SKILL.md" | wc -l | tr -d ' ') -> $(tr -d '\r' < "$S/$1/SKILL.proposed.md" | wc -l | tr -d ' ') lines) — $text"
             diff <(tr -d '\r' < "$S/$1/SKILL.md") <(tr -d '\r' < "$S/$1/SKILL.proposed.md") | grep '^[<>]' | head -n 12 | sed 's/^/             /';;
    MERGE)   k="$1"; shift; echo "  merge    $* into $k (new text from SKILL.proposed.md; $* retired) — $text";;
  esac
done
if [ "$MODE" = "plan" ] || [ "$YES" != "yes" ]; then
  echo "Nothing changed. Show this plan to the user; apply only after they agree: skills.sh apply --yes"
  [ "$MODE" = "apply" ] && exit 3
  exit 0
fi

# ---- apply ----
state_lock
TS="$(date +%Y%m%d%H%M%S)"; mkdir -p "$RET"
retire() { # <skill> <reason>
  mv "$S/$1" "$RET/$1-$TS"
  printf '%s\t%s\t%s\n' "$(today)" "$1" "$2" >> "$RET/retired.tsv"
  [ -f "$IDX" ] && tr -d '\r' < "$IDX" | awk -F '|' -v n="$1" '{ k = $2; gsub(/^ +| +$/, "", k) } k != n' > "$IDX.tmp" && mv "$IDX.tmp" "$IDX"
}
while IFS="$(printf '\t')" read -r verb names text; do
  [ -n "$verb" ] || continue
  set -- $names
  case "$verb" in
    DROP) retire "$1" "dropped: $text";;
    TRIGGER) tr -d '\r' < "$IDX" | HX_N="$1" HX_T="$text" awk -F '|' 'BEGIN { OFS = "|" } { k = $2; gsub(/^ +| +$/, "", k) } k == ENVIRON["HX_N"] { $4 = " " ENVIRON["HX_T"] " " } { print }' > "$IDX.tmp" && mv "$IDX.tmp" "$IDX";;
    REWRITE|MERGE)
      k="$1"; mkdir -p "$RET/$k-$TS.before"
      cp "$S/$k/SKILL.md" "$RET/$k-$TS.before/SKILL.md"
      tr -d '\r' < "$S/$k/SKILL.proposed.md" > "$S/$k/SKILL.md"; rm -f "$S/$k/SKILL.proposed.md"
      printf '%s\t%s\t%s\n' "$(today)" "$k" "$(echo "$verb" | tr 'A-Z' 'a-z'): $text (old text in memory/retired-skills/$k-$TS.before)" >> "$RET/retired.tsv"
      if [ "$verb" = "MERGE" ]; then shift; for o in "$@"; do retire "$o" "merged into $k: $text"; done; fi;;
  esac
done <<EOF
$ACTIONS
EOF
mkdir -p "$HARNESS_DIR/memory/archive"
mv "$PROPOSALS" "$HARNESS_DIR/memory/archive/skills-curate-$TS.md"
n="$(printf '%s' "$ACTIONS" | grep -c .)"
log_event skills "curate: $n proposal(s)"
echo "Applied $n proposal(s). Old texts and retired skills are in harness/memory/retired-skills/."
echo "Next: bash harness/bin/doctor.sh   (it must show no skill warnings), then show git status to the user."
