#!/usr/bin/env bash
# harness/bin/curate.sh — keep the lessons file short and correct. The AI proposes, a person
# approves, this script applies. Nothing is deleted: removed lessons move to a retired file,
# which also stops them from being recorded or promoted again.
#
#   curate.sh                show every lesson, likely duplicates, and how to write proposals
#   curate.sh plan           check the proposals file and show what would change
#   curate.sh apply --yes    apply it (then the proposals file is archived)
#
# Proposals file (default harness/memory/curate.md), one proposal per line:
#   DROP   L0004 | why it is no longer true or useful
#   REWORD L0005 | the clearer text
#   MERGE  L0003 L0007 | one lesson that replaces both
# Lines that start with # and blank lines are ignored.
#
# The main harness runs the same script on its brain with --lessons, --retired, --proposals,
# --prefix G and --events.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LESSONS="$HERE/memory/lessons.md"; RETIRED="$HERE/memory/retired.md"
PROPOSALS="$HERE/memory/curate.md"; EVENTS="$HERE/progress/events.log"; PREFIX="L"
SCORES="$HERE/progress/scores.tsv"
MODE="show"; YES="no"
while [ $# -gt 0 ]; do
  case "$1" in
    plan|apply) MODE="$1"; shift;;
    --yes) YES="yes"; shift;;
    --lessons) LESSONS="$2"; shift 2;;
    --retired) RETIRED="$2"; shift 2;;
    --proposals) PROPOSALS="$2"; shift 2;;
    --events) EVENTS="$2"; SCORES=""; shift 2;;
    --prefix) PREFIX="$2"; shift 2;;
    *) echo "curate.sh: unknown argument $1" >&2; exit 1;;
  esac
done
die() { echo "curate.sh: $1" >&2; exit 1; }
today() { date +%Y-%m-%d; }
clean_text() { printf '%s' "$1" | tr '\n\t\r' '   ' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//' -e 's/ | / \/ /g'; }
norm() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -s '[:space:]' ' ' | sed -e 's/^ //' -e 's/ $//'; }
live() { [ -f "$LESSONS" ] && tr -d '\r' < "$LESSONS" | grep -E "^- $PREFIX[0-9]+ \\| " || true; }
retired_lines() { [ -f "$RETIRED" ] && tr -d '\r' < "$RETIRED" | grep -E "^- $PREFIX[0-9]+ \\| " || true; }
field() { # <line> <n> : the nth " | " field; the last field (text) keeps any " | " inside it
  printf '%s\n' "$1" | awk -v n="$2" '{ c = split($0, p, " [|] "); if (n < 5) print p[n]; else { t = p[5]; for (i = 6; i <= c; i++) t = t " | " p[i]; print t } }'
}
line_of() { live | grep -E "^- $1 \\| " | head -n 1; }

[ -f "$LESSONS" ] || die "no lessons file at $LESSONS"

if [ "$MODE" = "show" ]; then
  n="$(live | wc -l | tr -d ' ')"
  echo "== $n lesson(s) in $LESSONS =="
  live
  echo
  echo "== Likely duplicates (same words, ignoring case and punctuation) =="
  dups="$(live | awk '{ c = split($0, p, " [|] "); t = p[5]; for (i = 6; i <= c; i++) t = t " " p[i]
           k = tolower(t); gsub(/[^a-z0-9 ]/, " ", k); gsub(/ +/, " ", k); sub(/^ /, "", k); sub(/ $/, "", k)
           id = p[1]; sub(/^- /, "", id); if (k in seen) print seen[k] " " id; else seen[k] = id }')"
  if [ -n "$dups" ]; then printf '%s\n' "$dups" | sed 's/^/  MERGE candidates: /'; else echo "  (none found by exact words; still look for lessons that say the same thing)"; fi
  echo
  echo "To curate: write proposals in $PROPOSALS, one per line:"
  echo "  DROP   ${PREFIX}0004 | why it is no longer true or useful"
  echo "  REWORD ${PREFIX}0005 | the clearer text"
  echo "  MERGE  ${PREFIX}0003 ${PREFIX}0007 | one lesson that replaces both"
  echo "Then: curate.sh plan, show it to the user, and only after they agree: curate.sh apply --yes"
  exit 0
fi

[ -f "$PROPOSALS" ] || die "no proposals file at $PROPOSALS (run curate.sh with no arguments for the format)"

# ---- parse and check every proposal before anything changes ----
ACTIONS=""; USED=" "; ERR=""; NEWTEXTS=""
while IFS= read -r raw; do
  line="$(printf '%s' "$raw" | tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
  case "$line" in ''|'#'*) continue;; esac
  head="${line%% | *}"; text="${line#* | }"
  [ "$head" != "$line" ] || { ERR="$ERR\n  no ' | ' separator: $line"; continue; }
  text="$(clean_text "$text")"
  verb="$(printf '%s' "$head" | awk '{ print toupper($1) }')"
  ids="$(printf '%s' "$head" | awk '{ for (i = 2; i <= NF; i++) printf "%s ", $i }')"
  [ -n "$text" ] || { ERR="$ERR\n  empty text or reason: $line"; continue; }
  count=0
  for id in $ids; do
    count=$(( count + 1 ))
    printf '%s' "$id" | grep -qE "^$PREFIX[0-9]+$" || { ERR="$ERR\n  not a lesson id: $id"; continue; }
    [ -n "$(line_of "$id")" ] || ERR="$ERR\n  $id is not a live lesson"
    case "$USED" in *" $id "*) ERR="$ERR\n  $id is used in more than one proposal";; esac
    USED="$USED$id "
  done
  case "$verb" in
    DROP|REWORD) [ "$count" -eq 1 ] || ERR="$ERR\n  $verb takes exactly one id: $line";;
    MERGE) [ "$count" -ge 2 ] || ERR="$ERR\n  MERGE takes two or more ids: $line";;
    *) ERR="$ERR\n  unknown verb $verb (DROP, REWORD, MERGE): $line"; continue;;
  esac
  if [ "$verb" != "DROP" ]; then
    k="$(norm "$text")"
    if live | while IFS= read -r l; do [ "$(norm "$(field "$l" 5)")" = "$k" ] && echo x; done | grep -q x; then
      ERR="$ERR\n  new text is already a live lesson: $text"
    fi
    if retired_lines | while IFS= read -r l; do [ "$(norm "$(printf '%s\n' "$l" | awk '{ c = split($0, p, " [|] "); t = p[7]; for (i = 8; i <= c; i++) t = t " | " p[i]; print t }')")" = "$k" ] && echo x; done | grep -q x; then
      ERR="$ERR\n  new text was retired before: $text"
    fi
    case "$NEWTEXTS" in *"|$k|"*) ERR="$ERR\n  two proposals produce the same text: $text";; esac
    NEWTEXTS="$NEWTEXTS|$k|"
  fi
  ACTIONS="$ACTIONS$verb	$ids	$text
"
done < "$PROPOSALS"

[ -z "$ERR" ] || { printf 'Nothing changed. Fix these in %s:%b\n' "$PROPOSALS" "$ERR" >&2; exit 1; }
[ -n "$ACTIONS" ] || die "the proposals file has no proposals"

echo "Plan for $LESSONS:"
printf '%s' "$ACTIONS" | while IFS="$(printf '\t')" read -r verb ids text; do
  case "$verb" in
    DROP)   echo "  retire  $ids— $text";;
    REWORD) echo "  reword  $ids-> $text";;
    MERGE)  echo "  merge   $ids-> one new lesson: $text";;
  esac
done

if [ "$MODE" = "plan" ] || [ "$YES" != "yes" ]; then
  echo "Nothing changed. Show this plan to the user; apply only after they agree: curate.sh apply --yes"
  [ "$MODE" = "apply" ] && exit 3
  exit 0
fi

# ---- apply ----
TODAY="$(today)"
max="$( { live; retired_lines; } | sed -E "s/^- ${PREFIX}0*([0-9]+) .*\$/\\1/" | sort -n | tail -n 1)"
next=$(( ${max:-0} + 1 ))
[ -f "$RETIRED" ] || printf '# Retired lessons\n\nRemoved by curate.sh; kept for the record. A lesson with the same text cannot be recorded or promoted again.\nFormat: `- id | retired on | reason | original date | scope or source | tag | text`\n\n' > "$RETIRED"
TMP="$LESSONS.tmp"; tr -d '\r' < "$LESSONS" > "$TMP"
ADD=""
while IFS="$(printf '\t')" read -r verb ids text; do
  [ -n "$verb" ] || continue
  case "$verb" in
    DROP)
      id="${ids% }"; l="$(line_of "$id")"
      printf -- '- %s | %s | dropped: %s | %s | %s | %s | %s\n' "$id" "$TODAY" "$text" "$(field "$l" 2)" "$(field "$l" 3)" "$(field "$l" 4)" "$(field "$l" 5)" >> "$RETIRED"
      grep -vE "^- $id \\| " "$TMP" > "$TMP.2"; mv "$TMP.2" "$TMP"
      ;;
    REWORD)
      id="${ids% }"; l="$(line_of "$id")"
      printf -- '- %s | %s | reworded | %s | %s | %s | %s\n' "$id" "$TODAY" "$(field "$l" 2)" "$(field "$l" 3)" "$(field "$l" 4)" "$(field "$l" 5)" >> "$RETIRED"
      HX_ID="$id" HX_TEXT="$text" awk '{ if (index($0, "- " ENVIRON["HX_ID"] " | ") == 1) { split($0, p, " [|] "); print p[1] " | " p[2] " | " p[3] " | " p[4] " | " ENVIRON["HX_TEXT"] } else print }' "$TMP" > "$TMP.2"
      mv "$TMP.2" "$TMP"
      ;;
    MERGE)
      newid="$(printf '%s%04d' "$PREFIX" "$next")"; next=$(( next + 1 ))
      scope=""; tag=""
      for id in $ids; do
        l="$(line_of "$id")"; s="$(field "$l" 3)"
        if [ "$PREFIX" = "L" ]; then [ "$s" = "global" ] && scope="global"; [ -n "$scope" ] || scope="project"
        else if [ -z "$scope" ]; then scope="$s"; elif [ "$scope" != "$s" ]; then scope="several"; fi; fi
        [ -n "$tag" ] || tag="$(field "$l" 4)"
        printf -- '- %s | %s | merged into %s | %s | %s | %s | %s\n' "$id" "$TODAY" "$newid" "$(field "$l" 2)" "$s" "$(field "$l" 4)" "$(field "$l" 5)" >> "$RETIRED"
        grep -vE "^- $id \\| " "$TMP" > "$TMP.2"; mv "$TMP.2" "$TMP"
      done
      ADD="$ADD- $newid | $TODAY | $scope | $tag | $text
"
      ;;
  esac
done <<EOF
$ACTIONS
EOF
printf '%s' "$ADD" >> "$TMP"
mv "$TMP" "$LESSONS"
mkdir -p "$(dirname "$PROPOSALS")/archive"
mv "$PROPOSALS" "$(dirname "$PROPOSALS")/archive/curate-$(date +%Y%m%d%H%M%S).md"
n="$(printf '%s' "$ACTIONS" | grep -c .)"
if [ -n "$EVENTS" ] && [ -d "$(dirname "$EVENTS")" ]; then printf '%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" curate "$n proposal(s)" >> "$EVENTS"; fi
if [ -n "$SCORES" ] && [ -d "$(dirname "$SCORES")" ]; then printf '%s\tcurate\t-\t%s proposal(s)\n' "$TODAY" "$n" >> "$SCORES"; fi
echo "Applied $n proposal(s). Lessons now: $(live | wc -l | tr -d ' '). Retired lessons are in $RETIRED."
