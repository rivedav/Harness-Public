# Verification

A feature is done only when all of these are true:

1. It has tests that cover every criterion listed for it in `harness/features.json`.
2. The test command in `harness/config.sh` (`TEST_COMMAND`) exits 0.
3. The documents it affects are updated (architecture, infrastructure, design, domain, specs,
   conventions) and recorded: `bash harness/bin/feature.sh docs <id> updated "architecture design"`
   (the script checks those files changed since the feature started), or
   `feature.sh docs <id> none "why nothing changed"`.
4. The reviewer recorded APPROVE with `bash harness/bin/feature.sh review <id> APPROVE "reasons"`
   (unless `REQUIRE_REVIEW="no"`), no lesson is due and no question is open.
5. Every added role the feature needs has a latest report with `Verdict: PASS`: those the leader
   named, those marked `required: always`, and those whose `paths:` match a changed file
   (`bash harness/bin/feature.sh roles <id>` lists them).
6. `bash harness/bin/feature.sh done <id> "summary"` succeeded. That script checks 2 to 5 itself
   and refuses if any fails; do not change `features.json` by hand to get around it. It also adds
   the feature to `requirements.md`.

While working, run `bash harness/bin/feature.sh check <id>` instead of the bare test command:
each failing run counts as an attempt, and after `MAX_ATTEMPTS` (or the same failure three times
in a row) the feature waits on the user (with `DECIDE="advisor"` it first moves up a model rung).
To look without counting an attempt, use `feature.sh test <id>`. A command that needs a resource
named in `SERIAL_RESOURCES` runs through `feature.sh serial <id> <resource> -- <command>`.

Never weaken, skip or delete a test to make it pass. If a test is wrong, say so and ask.

If hooks are installed, the stop hook also refuses to end a turn while a feature is in progress
and the tests fail, unless the feature waits on the user.
