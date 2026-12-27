# Verification

A feature is done only when all of these are true:

1. It has tests that cover every criterion listed for it in `harness/features.json`.
2. The test command in `harness/config.sh` (`TEST_COMMAND`) exits 0.
3. The documents it affects are updated (architecture, infrastructure, design, domain, specs,
   conventions) and recorded: `bash harness/bin/feature.sh docs <id> updated "architecture design"`
   (the script checks those files changed since the feature started), or
   `feature.sh docs <id> none "why nothing changed"`, or in a batch `feature.sh docs <id> batch "..."`
   for documents left to the documentation pass.
4. The reviewer recorded APPROVE with `bash harness/bin/feature.sh review <id> APPROVE "reasons"`
   (a batch's low- and medium-risk tasks may share one: `review F001,F002 APPROVE`; a high-risk
   feature never does), unless `REQUIRE_REVIEW="no"`; no lesson is due and no question is open.
   With `REVIEW_GRANULARITY="final_check"` in team mode, a low- or medium-risk task of the open
   batch needs no APPROVE here: the final check of the pull request replaces it (below).
5. Every added role the feature needs has a latest report with `Verdict: PASS`: those the leader
   named, those marked `required: always`, and those whose `paths:` match a changed file
   (`bash harness/bin/feature.sh roles <id>` lists them, and any role this change does not need). In a batch a
   combined report `<role>_<batch>.md` counts for the tasks in its `Covers:` line; a high-risk feature needs its own.
6. Every automatic check the user approved (`harness/checks.tsv`, from `learn.sh check approve`, and the global ones in `harness/global-checks.tsv`)
   passes in the feature's folder after the tests.
7. `bash harness/bin/feature.sh done <id> "summary"` succeeded. That script checks 2 to 6 itself
   and refuses if any fails; do not change `features.json` by hand to get around it. It also adds
   the feature to `requirements.md`.

In team mode a pull request also needs its batch closed and the documentation pass done:
`bash harness/bin/batch.sh docs`, the documenter, `bash harness/bin/batch.sh close --pr`.

With `REVIEW_GRANULARITY="final_check"` the finished tasks wait on the integration branch
`harness/pr-<batch>` (folder `.worktrees/_pr`), and the user's branch takes them only at
`batch.sh close --pr`. That close refuses until:

- `harness/progress/final_check.md` has a row for every criterion of every task on that branch, each
  SHIPPED with evidence (a `path:line`, or `test` and the test's name), or MISSING or DIFFERENT and
  accepted by the user (`batch.sh accept`); its verdict is PASS (a FINDINGS verdict passes only when the
  user accepted every row that is not SHIPPED); and it is newer than the branch's last commit. Not needed
  when every task on the branch is high risk and was reviewed on its own (`feature.sh done` records it in
  `progress/int_own`), no finding was ever recorded and nothing was committed there since (after a `batch.sh sync`
  or a fix the report is needed again); `batch.sh final` says so;
- no finding from `batch.sh fix` is still open;
- `TEST_COMMAND` and the approved checks pass once on the integration branch. The test run is left out only
  when the branch is still exactly the commit `feature.sh done` tested with the same `TEST_COMMAND`
  (`progress/int_tested`); the approved checks always run;
- the user's branch can be fast-forwarded to it (otherwise `batch.sh sync` first).

Before any reviewer (with `PRE_REVIEW="yes"`): `bash harness/bin/feature.sh ready <id>` runs
`PRE_REVIEW_COMMAND` and the approved checks in the feature's folder and records the files' tree id;
`feature.sh review` refuses while that record is missing or the files or those commands changed since.
`batch.sh final` runs the same checks on the integration branch before it prints the reviewer's brief.
With `HYGIENE_CMD` set, both also show its report on unused and copied code. It is no gate: nothing is
refused because of what it finds.

While working, run `bash harness/bin/feature.sh check <id>` instead of the bare test command:
each failing run counts as an attempt, and after `MAX_ATTEMPTS` (or the same failure three times
in a row) the feature waits on the user (with `DECIDE="advisor"` it first moves up a model rung).
To look without counting an attempt, use `feature.sh test <id>`. A command that needs a resource
named in `SERIAL_RESOURCES` runs through `feature.sh serial <id> <resource> -- <command>`.

Never weaken, skip or delete a test to make it pass. If a test is wrong, say so and ask.

If hooks are installed, the stop hook also refuses to end a turn while a feature is in progress
and the tests fail, unless the feature waits on the user.
