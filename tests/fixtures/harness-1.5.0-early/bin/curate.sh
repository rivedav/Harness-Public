#!/usr/bin/env bash
# bin/curate.sh — tidy the brain's global lessons (brain/lessons.md). Same rules as a project's
# harness/bin/curate.sh: the AI proposes, the user approves, the script applies.
#   curate.sh                show the lessons, likely duplicates and the proposal format
#   curate.sh plan           check brain/curate.md and show what would change
#   curate.sh apply --yes    apply it
# Retired lessons go to brain/retired.md; sync never promotes the same text again.
# After applying, run sync so every project gets the new global lessons.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
brain_init
exec bash "$PKG/harness/bin/curate.sh" "$@" --lessons "$GLESSONS" --retired "$GRETIRED" \
  --proposals "$BRAIN/curate.md" --prefix G --events "$MEVENTS"
