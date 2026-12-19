# Roles index

The roles are the harness's sub-agents. The leader reads this table and hands work to a role
when its trigger matches. Open a role's file only when you are about to act in that role.

| Role | File | What it does (its description) | When the leader uses it (trigger) | May it mark a feature done? |
|---|---|---|---|---|
| leader | `leader.md` | Runs the session and the feature loop; plans, delegates, asks the user, finishes with `feature.sh`; never writes the feature's code | Always: every session starts here | Yes, through `feature.sh done` |
| implementer | `implementer.md` | Implements one feature: tests first, minimum code, updated docs, report in `impl_<id>.md` | Every feature, after `feature.sh start` | No |
| reviewer | `reviewer.md` | Checks one feature independently, a batch's low- and medium-risk tasks together, or every criterion of a pull request in the final check: checks the tests, criteria and docs, records APPROVE or REJECT or writes `final_check.md`; never fixes code | Every feature, once `impl_<id>.md` exists; in a batch as `batch.sh review` says; with `REVIEW_GRANULARITY="final_check"` also on `batch.sh final` and each `batch.sh refix` | No (records the verdict) |
| arbiter | `arbiter.md` | Settles one technical dispute between agents with a ruling A, B or ESCALATE and evidence; never changes code, never decides business rules or risks | Only when `feature.sh arbitrate` opened `progress/dispute_<id>.md` | No (`feature.sh ruling` records it) |
| scout | `scout.md` | Reads one ready feature before it is built and reports which files and shared resources it will touch, its risk and size, and any missing business rule; never changes anything | Team mode (PARALLEL above 1): each feature `batch.sh scouts` lists, before `batch.sh plan` | No |
| documenter | `documenter.md` | Runs the documentation pass once per pull request: writes the changes the tasks listed, from `batch.sh docs` only; never scans the repository; changes documents only | Team mode: no task in progress, before `batch.sh close --pr` (with `DOC_PASS_MODE="per_batch"`: before every `batch.sh close`; in final-check mode it edits the documents in `.worktrees/_pr`) | No (the close commits its documents) |
| db-reviewer | `db-reviewer.md` | Checks a feature's database changes: forward-only and repeatable migrations, indexes, no unapproved data loss, access rules, module boundaries; never changes or runs a migration | Features that change the schema, a migration, SQL or an access policy (matched by its `paths:`), once `impl_<id>.md` exists; always per feature | No |
| test-reviewer | `test-reviewer.md` | Checks a feature's test changes: weakened, skipped or deleted assertions, missing negative, boundary and permission cases, timing waits, unverified mocks; never changes tests | Features that change tests or test settings (matched by its `paths:`), once `impl_<id>.md` exists; in a batch as `batch.sh review` says | No |
| sanity-checker | `sanity-checker.md` | Checks a milestone as a whole: consistent screens and workflows, leftover placeholders, tracked follow-ups, translation parity, release readiness; never changes anything | Release-check features only (`feature.sh add "Release check: ..." --after ...`), named with `feature.sh roles <id> sanity-checker` | No |

## When an added role is required

- `required: always` in its front matter: for every feature.
- `paths: "<patterns>"`: for a feature that changed a file one of them matches. A pattern is matched
  against the path from the project root; `*` also crosses `/`, and letter case counts. An entry
  ending in `/` is a folder at the root only, so `tests/` needs `*/tests/*` beside it.
- `required: release`: only when the leader names it on a release-check feature.
- None of these: when the leader names it by the trigger above (`feature.sh roles <id> <role>`).

`bash harness/bin/feature.sh roles <id>` shows the matched roles, the record and each report. `done`
refuses while a required or matched role has no PASS report, unless the leader recorded
`roles <id> none "why"` for a match.

With `SECURITY_REVIEW_MODE="high_risk_or_pr"`: a high-risk feature always needs a security-reviewer report of
its own (when the project has the role; `none` cannot waive it). For the low- and medium-risk tasks of
a batch, one combined report of the security-reviewer or test-reviewer, `<role>_<batch>.md`, counts for
each task in its `Covers:` line. A change of documents and styles only needs neither role, unless
the leader named it. With `"every_task"`: one report per feature.

With `REVIEW_GRANULARITY="final_check"` (team mode): these role reports are still required at `done`.
Only the reviewer's verdict on a low- or medium-risk task of the open batch is replaced, by one final
check per pull request (`leader.md`, "Final check"). A high-risk task keeps its own review and security
review, and the final check does not repeat them.

## What every role file must have

1. Front matter with `name:` (the file name without `.md`) and `description:`, one to three
   sentences that say **what the role does, what it never does, and when to use it**. Tools that
   register sub-agents choose them by this text, so write it for a reader who sees nothing else.
2. A card table: Purpose, Used when, Receives, Produces, May, May not, Done when, Hands back to.
3. Steps, and Rules.

`bash harness/bin/doctor.sh` reports a role file without a `name:` or `description:`, or one
missing from this table. Start a new role from `_template.md`.

## Adding a role (a new sub-agent)

Easiest: ask the AI ("Add a <job> agent that ... for features that ..."); it follows
`harness/skills/add-role/SKILL.md`. By hand:

1. `bash harness/bin/role.sh add <name> "<description>" "<trigger>" [--skill <skill>]`. It writes
   the role file, its row in this table, the skill skeleton and (in Claude Code) the sub-agent
   file, and refuses bad input.
2. Replace every TODO in the files it lists.
3. `bash harness/bin/doctor.sh` shows no warning for it. Nothing else is needed: the leader
   follows this table.

If the AI tool can run sub-agents, the leader starts one per role and gives it only the role file
and the feature. If it cannot, the same AI follows each role file in turn.

In Claude Code, `role.sh add` also registers the role as a native sub-agent. For other tools,
register it in the tool's own folder with
the **same name and description** as the role file, and instructions that say only "Read and
follow harness/roles/<name>.md". Claude Code: `.claude/agents/<name>.md` with front matter
`name:` and `description:`. Codex: `.codex/agents/<name>.toml` (format UNVERIFIED; check the
Codex docs). Keep the role's content here, in one place.
