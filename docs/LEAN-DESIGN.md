# Harness design, as built (version 1.9.0)

**Status: built and tested on 2026-12-12; team mode (1.4.0) tested on 2026-12-14; for 1.5.0 to 1.7.0 see the last rows of section 6.** This describes what is in this folder. The larger
design documents next to this file (`ARCHITECTURE.md`, `SPECIFICATION.md`, `sops/`, `schemas/`)
are earlier background and do not describe the build.

Inputs: the research report (`../reports/`), the user's reference harness, and the user's
"Multi-App Agent Harness Architecture Reference".

## 1. Shape

Two tiers, shell only, driven by `AGENTS.md`.

| Tier | Where | Holds |
|---|---|---|
| Main harness | one folder: either next to the projects (a sibling) or the folder that contains them | package, installer, registry, global memory ("brain"), reports |
| Project harness | `<project>/harness/` in each project | protocol scripts, features, progress, memory, docs, roles, optional hooks |

Every AI enters through the project's `AGENTS.md` (Claude Code through a `CLAUDE.md` that
imports it). Nothing is installed per AI. Hooks are the one optional per-tool part.

## 2. Layout

    <main>/
      AGENTS.md, CLAUDE.md, README.md, INSTALL.md, hm.cmd
      bin/        scan install install-all install-main uninstall sync sync-all status report scorecard learn
                  curate catalog skills hm lib  (.sh)
      package/    AGENTS.block.md  CLAUDE.block.md  harness/   (the template)
                  profiles/<name>/   profile.sh  harness/  rows/   (added with install --profile)
      brain/      registry.tsv  INDEX.md  lessons.md  retired.md  catalog.md  skills/  events.log  archive/

    <project>/
      AGENTS.md   (one marked harness block)        CLAUDE.md  (one marked block: @AGENTS.md)
      harness/
        config.sh            the one place for project settings
        init.sh  init.cmd    health check + briefing        hx.cmd  Windows entry for all commands
        features.json        one feature per line; changed only by bin/feature.sh
        bin/                 feature batch role skills learn recall catalog curate score status doctor
                             hx lib teamlib  (.sh)
        progress/            current.md  history.md  scores.tsv  question_<id>.md  events.log  archive/
        memory/              lessons.md  retired.md  global.md  catalog.md  catalog-global.md  decisions.md
        docs/                index  architecture  infrastructure  design  domain  conventions
                             verification  escalation  requirements (.md)  specs/  (+ a profile's own)
        skills/              index.md (routing table)  global/ (from the brain)
        roles/               index  leader  implementer  reviewer  arbiter  scout  documenter
                             db-reviewer  test-reviewer  sanity-checker (.md)  (+ a profile's own)
        hooks/               stop_until_green.sh  secrets_guardian.sh  claude.settings.json  codex.hooks.json

## 3. Where each idea came from

| Feature | Source | Where |
|---|---|---|
| `AGENTS.md` as short entry point, pointer files for other tools | Reference harness; architecture reference §1; OpenAI harness article | `package/AGENTS.block.md` |
| Feature list, progress current/history, leader/implementer/reviewer | Reference harness; Anthropic long-running-agents post | `features.json`, `progress/`, `roles/` |
| Two tiers: main router + per-project harness | Architecture reference §2–3 | main folder + `harness/` |
| Deterministic snapshot at boot (git state, last green commit, open work) | Architecture reference §4A | `harness/init.sh` |
| 4-step loop: boot, checkpoint, execute and review, persist | Architecture reference §4B | AGENTS block; `feature.sh start/done` |
| Checkpoint and rollback | Architecture reference §4C | `feature.sh start` / `rollback` |
| Date-range summaries from recorded facts | Architecture reference §4D | `bin/report.sh` |
| Skill index with progressive disclosure | Architecture reference §5 | `harness/skills/index.md`, `brain/skills/` |
| Marked blocks, dry-run, never overwrite edited files (checksum manifest), idempotent install | Research: Spec Kit, GSD Core, OpenSpec practice | `bin/install.sh` |
| Lessons, promotion to a global brain, push down | This build (user request for continuous memory and learning) | `learn.sh`, `bin/sync.sh` |
| Batches with fences, scouts, model ladder, documentation pass | This build (1.4.0; `specs/2026-12-14-team-mode-design.md`) | `batch.sh`, `teamlib.sh` |
| Serial resources with a queue, specialists called for by the changed paths, release check, profiles | This build (1.5.0) | `feature.sh serial`, `roles/`, `package/profiles/` |
| Combined reviews by risk, one documentation pass per pull request | This build (1.5.0) | `batch.sh review`, `docs`, `close --pr`; `feature.sh review F001,F002` |
| One final spec-vs-shipped check per pull request on an integration branch, fix-only re-reviews, lessons with root causes, proposed automatic checks, per-batch measurement | This build (1.5.0, second step; user request: each change reviewed once) | `batch.sh final`, `fix`, `fixed`, `refix`, `accept`, `sync`; `learn.sh --cause`, `learn.sh check`; `score.sh --batches` |
| No duplicate work at `close --pr`: no combined final check when every task was reviewed on its own, no second test run on the commit `done` tested; implementers list every check run | This build (1.6.0) | `progress/int_own`, `int_tested`; `teamlib.sh` `int_own_only`, `int_tested_at`; `roles/implementer.md` step 4b |
| Checks for every project, promoted only from the gated `checks.tsv`; upgrade of all idle projects; the integration branch kept while work hangs on it | This build (1.8.0) | `global-checks.tsv`, `lib.sh` `_checks_load`, `learn.sh check`, `bin/sync.sh`, `bin/sync-all.sh`, `teamlib.sh` `_int_users` |
| Builders start by rung position (`START_RUNGS`), low risk on the cheapest rung with its own step-up; no scout for a pre-scoped spec, `plan --no-scout`; UI and e2e checks scoped to the feature; zero-token tips | This build (1.8.1) | `teamlib.sh` `_start_rungs`, `_scout_file`, `token_tips`; `feature.sh` `record_attempt`; `batch.sh plan`/`check`; `roles/implementer.md` 4b |
| Where the time goes (timing.tsv, `score.sh --time`), mechanical checks before any reviewer (`feature.sh ready`, diff summary), quick tests while building, lanes of a serial resource, harness scripts in WSL with the project commands in Git Bash | This build (1.7.0) | `lib.sh`, `feature.sh ready`, `score.sh --time` |

## 4. Deliberate differences from the two reference documents

| Reference says | Built | Why |
|---|---|---|
| Main harness in the parent folder of all projects | **Both layouts work.** The main harness can be the parent folder itself (as the reference describes) or a sibling folder next to the projects. Tested both. | Trade-off of the parent layout: Claude Code loads the parent `AGENTS.md`/`CLAUDE.md` (the orchestrator rules) into every project session below it, including projects that do not use the harness; Codex does not read above a project's git root. The sibling layout keeps the orchestrator rules out of project sessions. |
| `CODEX.md` pointer file | Not created | Codex reads `AGENTS.md` directly; no vendor page documents a `CODEX.md`. |
| Pointers may be symlinks | `@AGENTS.md` import | Symlinks are unreliable on Windows. |
| State in `.harness/` plus `docs/`, `specs/`, `skills/`, `init.sh` at the project root | Everything under one visible `harness/` | Installing into a working project must not collide with its own `docs/` or `init.sh`. |
| JSON and JSONL state (`tasks.json`, `progress.jsonl`, `registry.json`) | `features.json` in a fixed one-line-per-feature form; logs and registry as tab-separated text | Shell-only: no JSON parser is available without adding a dependency. |
| Rollback by `git reset --hard <checkpoint>` | Uncommitted work goes into a named `git stash`; commits are left for a person, with the reset command printed | Same result for the working tree, but nothing is destroyed. |
| Projects append to the main activity log | Main harness **pulls** (sync, report) | An AI working inside one project may be sandboxed to that project and unable to write outside it. |
| Python hooks, `python3` in `init.sh` (reference harness) | Shell only | On the user's Windows machine `python`/`python3` resolve to the Microsoft Store launcher location and `bash` on the PowerShell path is the WSL launcher. Git's bash is the one runtime that is always present with Git. `.cmd` wrappers find it. |
| Test command written in three files (reference harness) | `harness/config.sh` only | Three copies drift. |
| Optional third "verifier" role | Not included | Keep roles to what the reference harness had; add a role file if a project needs it. (1.5.0 ships three specialists, each used only when it applies: section 5.) |

## 5. Deterministic behaviour

| Decision | Made by | Rule |
|---|---|---|
| Is the project ready to work on? | `init.sh` | Required files exist, `features.json` is well-formed, `TEST_COMMAND` exits 0 (or is empty, or `KNOWN_RED="yes"`). |
| What does the AI see at session start? | `init.sh` | Always: health, git state, last green commit, current work, feature counts, next feature, last N project lessons, last N global lessons. |
| Which feature is next? | `feature.sh next` | The one in progress, else the first pending one whose `after` features are done and that waits on no question. One in progress at a time. |
| May a feature be marked done? | `feature.sh done` | The last verdict recorded by `feature.sh review` since the feature started is APPROVE (unless `REQUIRE_REVIEW="no"`), a docs record exists (unless `REQUIRE_DOCS="no"`), no lesson is due, no question is open, and tests pass. No test command means no. Every refusal is counted. |
| Must a lesson be recorded? | `feature.sh` | After a rollback (no feature may start) or a REJECT (it may not be done) until `learn.sh` records a new lesson. A duplicate does not count. |
| Which lessons stay? | `curate.sh` | Only proposals the user approved are applied; removed lessons go to `retired.md` and cannot be recorded or promoted again; ids are never reused. |
| Is the project improving? | `score.sh`, `bin/scorecard.sh` | Per month: done and rollbacks from `history.md`, lessons from `lessons.md`, reviews and refusals from the committed `progress/scores.tsv`. |
| Is a kickoff needed? | `init.sh` | `docs/architecture.md` still starts with the template line. |
| Are the docs recorded? | `feature.sh docs` | Each document named as updated exists and its checksum differs from the one `start` recorded (new documents count as changed); for features started before 1.2.0, git diff against the checkpoint; with neither, accepted and marked UNVERIFIED. Or "none" with a reason. |
| Is a feature stuck? | `feature.sh check`, `done` | `MAX_ATTEMPTS` failing test runs since start, or the same failure signature (last 20 lines, digits removed, cksum) three times in a row: the feature waits on the user. |
| Is a feature over budget? | `init.sh`, `check` | Hours since `start` reach `FEATURE_BUDGET_HOURS`; a warning only. |
| Is a session active? | `install.sh`, `uninstall.sh`, `scan.sh`, `install-all.sh` | `harness/progress/.active` (written by every logged action and by `init.sh`) is younger than `ACTIVE_MINUTES`. |
| What joins the requirement catalog? | `bin/sync.sh` | Every entry a project recorded with `catalog.sh add`, unless the same text (ignoring case and spacing) is already there. |
| Are the docs healthy? | `doctor.sh` | Links resolve, every document is listed in `docs/index.md`, no template line left, docs changed within `DOC_STALE_AFTER` finished features, catalog entries decided; roles and skills have `name:`, `description:` and an index row. |
| What is remembered? | `learn.sh` | One line per lesson; an exact repeat (ignoring case and spacing) is not added twice. |
| What becomes global? | `bin/sync.sh` | Recorded with `--global`, or the same lesson text in two or more projects. |
| Which check becomes global? | `bin/sync.sh` | A line marked `global` in a registered project's committed `harness/checks.tsv` (written by `learn.sh check approve --global`; the gates refuse any other change to that file). Never `check-proposals.md`: any session may edit it. Not promoted: an approval no newer than the last one seen for that cause (`brain/promoted-checks.tsv`), another command for a cause that exists (reported), a command with an absolute path or a project's name. |
| Is a project idle? (`busy_reason`) | `bin/sync-all.sh` | No session within `ACTIVE_MINUTES`, no `progress/.batch`, `integration.tsv` or `parked_*`, no feature in progress, no uncommitted change outside `harness/`, and git can read it. In doubt it is busy. |
| May the integration branch go? (`_int_users`) | `batch.sh close --pr`, `cleanup`, `int_remove` | Only when no `start_<id>` record names it and no worktree of a feature in progress lacks that record. Checked before the tests and before the user's branch moves. |
| What changed between dates? | `bin/report.sh` | History lines, lesson lines, events and `git log` within the range. No AI summarising. |
| What does an install write? | `bin/install.sh` | The plan it prints first; harness-owned files are replaced; seeded roles, skills and doc templates are refreshed only if their checksum still equals the one in `harness/.seeded`; index tables only gain missing rows (keyed on the first cell); state and settings are never touched, except the settings passed as options. A second run plans nothing. |
| What does a profile add? | `bin/install.sh --profile <name>` | The files under `package/profiles/<name>/harness/`, by the same rules as seeded files, and its rows in the two index files; `PROFILE` in `config.sh`, and `HIGH_RISK` only when its value is empty. Later runs read `PROFILE`. An unknown name is refused. |
| Is an upgrade available? | `init.sh`, `status.sh` | The main package VERSION (path in `harness/.main`) is newer (`sort -V`) than the project's. |
| Is a new role well formed? | `role.sh add` | Name pattern, not reserved, not existing; description one line, 40+ characters, no `: ` or ` #`; trigger 10+ characters. It writes role, index row, skill skeleton, sub-agent file. |
| Do skills conflict? | `doctor.sh` | Same name, name not equal to folder, same trigger text, same name as a global skill, TODO left; sub-agent name and description equal the role's. Which rule is right is judgement (INSTALL.md T). |
| May a feature with added roles be done? | `feature.sh done` | A roles record (`roles <id> ...` or `none`) when some added role is neither `required: always`, nor `required: release`, nor has `paths:`; a role whose `paths:` cover a changed file must be on the record, unless the record is `none` with a reason, which waives only the roles that matched when it was recorded; each required role's report exists, is newer than the start and than `impl_<id>.md`, and its last `Verdict:` line is PASS. With `SECURITY_REVIEW_MODE="high_risk_or_pr"`: a high-risk feature always needs the `security-reviewer` role when the project has it (`none` does not waive it); a change of only documents and styles (instruction files excepted) needs neither it nor `test-reviewer` unless the leader named it; and a combined report may count (below). |
| Who reviews a batch task? | `batch.sh review`, `feature.sh review` | High risk: a reviewer and reports of its own. Low and medium risk: with `REVIEW_GRANULARITY="risk_based"` one verdict may name several (`review F001,F002 APPROVE`), all of them tasks of the open batch; a REJECT names one. A task's risk here is its rating, or high when a file it really changed reaches `HIGH_RISK`. `done` refuses a task approved in a combined review that is high risk now, that was changed since (its `impl_<id>.md` is newer), that left that batch, or when the setting is `per_task` by then. |
| When does a combined report count for a task? | `feature.sh done`, `roles` | `progress/<role>_<batch>.md`, only for `security-reviewer` and `test-reviewer`, and only when all hold: `SECURITY_REVIEW_MODE="high_risk_or_pr"`, team mode, the task is in the open checked batch, is not high risk and is on the `Covers:` line. Then the freshness and verdict rules of a per-task report apply. When both reports exist the newer one counts. |
| Which settings does an older project get? | `lib.sh` | A `config.sh` without a `SECURITY_REVIEW_MODE`, `REVIEW_GRANULARITY` or `DOC_PASS_MODE` line gets `every_task`, `per_task`, `per_batch`: the gates it had. An unknown value acts like these, and `doctor.sh` reports it. The template `config.sh` has `final_check`; a `risk_based` line keeps working as before. `MAX_FIX_ROUNDS` is 2 without a line. |
| Is the final check on? (`final_mode`) | `teamlib.sh` | `REVIEW_GRANULARITY="final_check"` and team mode (`PARALLEL` above 1). Otherwise every script behaves as without it. |
| Where does a finished task go in final mode? | `feature.sh start`, `done`, `batch.sh check` | `batch.sh check` creates `harness/pr-<batch>` in `.worktrees/_pr` from the user's branch when none is open (`progress/integration.tsv`). While it is open, worktrees start from it and `done` fast-forwards it with the exact tested commit; refused when it moved on. The user's branch is not touched before `close --pr`. |
| Who reviews what in final mode? | `feature.sh done`, `review`, `batch.sh review` | A low- or medium-risk task of the open batch needs no APPROVE at `done`; the tests, approved checks, docs record, role reports (combined security and test reports by `SECURITY_REVIEW_MODE`), lesson gate and fence still apply. A high-risk task, a task outside an open batch and a solo feature keep their own APPROVE and security report. `review F001,F002 APPROVE` is refused; a REJECT of one task is allowed. |
| Does the final check pass? (`final_problems`) | `batch.sh close --pr` | Every criterion (`<feature>.<n>`, from `features.json`) of every task done on the integration branch has a row in `progress/final_check.md`; each status is SHIPPED, MISSING or DIFFERENT (any case); each row holds a `path:line` or `test` and a name; each MISSING or DIFFERENT row is in `progress/accepted.tsv`; the verdict is PASS unless only accepted rows remain; the report is newer than the branch's last commit. |
| How is a finding fixed? | `batch.sh fix`, `fixed`, `refix` | `fix` records it (`progress/findings.tsv`), scores it and makes a lesson due; the rounds per criterion are its findings, and past `MAX_FIX_ROUNDS` `fix` refuses and writes the feature's question, so it waits on the user. `fixed` commits only the change in `.worktrees/_pr`, refused when there is none. `refix` prints only the finding, the fix diff and the affected tests (test files in that diff, and test files that name a changed file); it runs nothing. |
| When does the user's branch move in final mode? | `batch.sh close --pr` | In this order: no task running; the documentation pass; no open finding; `final_problems` empty; `TEST_COMMAND` once on the integration branch's last commit, in a test slot, and the approved checks; then a fast-forward of the user's branch, refused when it is not one (`batch.sh sync`). Then the report, findings and acceptances are archived and the integration branch removed. |
| Who may accept a difference or approve a check? | `batch.sh accept`, `learn.sh check approve` | Only the user. The scripts record the reason (10 characters or more) or the command, and print that only the user may run them; the role files forbid the AI to run them unasked. No script can tell who typed the command. |
| Which lessons does a builder see? (`lessons_for`) | `feature.sh start` | Up to 5 lessons with a cause other than `general`: first those whose `[paths: ...]` overlap the task's claims or changed files, then those whose cause words are in the feature's title. |
| When is an automatic check proposed? | `learn.sh` | After a lesson, when two or more project lessons have the same cause (not `general`) and neither `memory/check-proposals.md`, `checks.tsv` nor `global-checks.tsv` has it yet; a dismissed one is proposed again at the next lesson with its cause. The cause is required (`--cause`) while the due lesson comes from a finding, or from a REJECT with the final check on (older modes are unchanged). An approved check runs with `bash -c` in the task's folder after the tests at `done`, and at `close --pr`; the first failure refuses. |
| What is measured per batch? | `score.sh --batches` | From `scores.tsv`: the mode and time recorded by `batch_check` and `batch_close`, review rounds, findings, `escaped` events naming the batch's tasks, and `usage` tokens; "not reported" when no token count was recorded. One comparison per mode. |
| May two agents write state at once? | `state_lock` in `feature.sh`, `learn.sh`, `catalog.sh` | No: a lock folder with the owner pid; wait up to `LOCK_WAIT`; a dead owner's lock is taken over. |
| Who settles a dispute between agents? | `feature.sh arbitrate`, `ruling` | Technical: the arbiter, whose ruling counts only with evidence (form check); any other kind, an ESCALATE, a ruling without evidence, or a dispute past `MAX_ARBITRATIONS`: the user. `done` refuses while a dispute is open. |
| Which model does each sub-agent use? | `role.sh subagent`, `doctor.sh` | The `model:` in the role file (the arbiter: `ARBITER_MODEL`); doctor warns when the sub-agent file differs. |
| May a skills change be applied? | `skills.sh plan`, `apply --yes` | Only after every proposal passes: a project skill, not global, not a shipped skill dropped, proposed text with the right name, YAML-safe description, no TODO, no line that weakens the gates; retired texts are moved, not deleted. |
| May several features run at once? | `PARALLEL`, `feature.sh start/done/sync` | Only with `PARALLEL` above 1, each in a worktree; `done` fast-forwards the user's branch to the exact tested commit, under the lock; refused when the branch moved on (sync), after a conflicted sync without a new review, or when harness state was changed in the worktree. |
| Which features may be built together? (team mode, 1.4.0) | `batch.sh plan`, `batch.sh check` | Plan: features in list order with a scout report and no open question or unfinished dependency; claims (fence paths, the `SHARED_FILES` paths they reach, the scout's Shared names) may not overlap a taken task's, except that a name in `SERIAL_RESOURCES` may be claimed by several; at most `PARALLEL`; the first high-risk task that overlaps none joins when every taken task is low risk and a seat is free, or goes alone when nothing else is ready; the other high-risk ones wait. A document in one task's scout Docs, outside every `SHARED_FILES` path, joins that task's fence; the others are left to the documentation pass. Check refuses any plan that breaks these, a TODO brief, a scout Risk that is not low, medium or high, a fence missing a scout's Touches or a branch file, a fence on harness state, or a feature in progress outside the batch; a task parked inside the batch holds no seat, fence or risk rule, and a task checked into a freed seat joins the batch. It records the plan's checksum. Scout reports are read in either form (`Key: a b` or a `- item` list, bullets and `**bold**` allowed; notes after ` — ` or in brackets dropped); `Questions:` means none only when the whole answer says so. |
| May a feature start in team mode? | `feature.sh start` | With a batch open: only a task it lists, while the plan is unchanged since the check, within `PARALLEL`, a high-risk task only beside low-risk ones, never one whose claims overlap a running task's (a parked task that resumes). With none open and nothing in progress: one feature alone (main folder, or `--worktree`). A parked feature resumes in its worktree. |
| May a batch task be done? | `feature.sh done` | The 1.3.0 gates, and: the plan is unchanged since its check; the branch changed no file outside the task's fence (tracked, uncommitted or untracked; a rename counts both its paths); a high-risk task only while nothing but low-risk tasks runs; documents left to a pass (`docs <id> batch`) only while the task is in the open batch. |
| How many test runs at once? | `run_tests` | With `PARALLEL` above 1, one of `TESTS_AT_ONCE` slots (owner pid; a dead owner's slot is taken over); a run that waits says so; after `TEST_WAIT` seconds (`HX_SLOT_WAIT` overrides) it gives up with exit 75, and `check`, `test` and `done` then count no attempt and score no refusal. The session briefing never waits: it reports "not checked". |
| Who may use a serial resource now? | `feature.sh serial` | One command at a time per name in `SERIAL_RESOURCES`, across all features (a lock folder with the owner pid; a dead owner's is taken over). Others wait up to `SERIAL_WAIT` seconds (`HX_SLOT_WAIT` overrides), then exit 75. The command's exit code is returned; never an attempt, never scored. A name not in the setting is refused. |
| Which model and effort for a helper? | `feature.sh model`, `batch.sh` | A rung of `MODEL_LADDER`. With the default ladder: scout and documenter 1 (2 for a second run); implementer 2 for low and medium risk, 4 for high, plus one per REJECT or step-up since start; reviewer and added roles at least 3 and never below the implementer, at most 4 unless the risk is high, then at least 4, and never below a role's own `model:`; `security-reviewer` and `db-reviewer` never below 4; the arbiter its own setting, xhigh effort after a REJECT or step-up. The starting rungs are found from the models in the ladder, so another ladder works; capped at the top. Risk: the highest of the scout's, the plan's and the last `feature.sh risk` record; high when a claimed path reaches `HIGH_RISK`. |
| What waits on the user? (`DECIDE`) | `feature.sh ask`, `check`, `done` | `user`: as in 1.3.0. `advisor`: `ask` needs a reserved kind (security, data, money, compliance, permissions, business, irreversible); the attempt limit steps the task up a rung (attempts reset) until the top rung, then waits. A worktree feature that waits is parked: pending again, no seat, records kept. |
| When is the documentation pass due? | `batch.sh close`, `batch.sh docs` | `DOC_PASS_MODE="per_batch"`: before each close. `"per_pr"`: a close without `--pr` asks for no documenter report and adds the batch, its base commit and its finished tasks to `progress/docs_due.tsv`; one pass then covers every line, and `close --pr` checks each batch's documents against that batch's own base. A close is also final when the documenter's report for the batch already exists. |
| Is the merged batch still green? | `batch.sh close` | When reviews are combined: refused when a done task has no APPROVE (with `REQUIRE_REVIEW="yes"`). When a file outside `DOC_PATHS` changed after the commit that the last `done` tested, the tests run again in the main folder; failing tests refuse the close, and no free test slot is exit 75 with nothing recorded. |
| May a batch close? | `batch.sh close` | No task of the batch in progress, and only document changes (end of this row). For a final close also: the documenter's report newer than the last task finished, with `Verdict: PASS`; every document left to the pass (`docs <id> batch`) changed since the check or named on an `Unchanged:` line (a name means the same document in both: without `.md` a harness document, a bare `NAME.md` the root file of exactly that name when there is one); only files matching `DOC_PATHS` changed, never instruction or agent files (`AGENTS.md`, `CLAUDE.md`, `.claude/`, `harness/roles/`, `skills/`, `bin/`, `hooks/`), a rename counting both paths; the documentation is committed. |

What stays a matter of the AI following instructions: reading the briefing, using the roles,
keeping `current.md` current, recording lessons at all. Hooks narrow this in Claude Code and Codex.

### Design decision: one combined review, before the merges

One reviewer, one security reviewer and one test reviewer read all low- and medium-risk tasks of a
batch in one pass, when all of them are built and before the first `done`.

| Question | Answer |
|---|---|
| Why combine at all? | Several helpers each started with an empty context to read the same plan, rules and neighbouring code for small changes. One reader of the whole set also sees how the changes fit together. |
| Why not at `batch.sh close`? | `done` fast-forwards the user's branch. A review at close would come after the merges: unreviewed code would be on that branch, the worktrees would be gone, and a finding would need a new feature or a rollback of work that others were already built on. Before the merges, a finding is fixed in its own task's worktree and the other tasks are untouched. |
| What checks the merged whole, then? | The last task is synced before its `done`, so the tests there run on the whole batch. `close` is only a safety net: it runs the tests again when code changed after that. |
| Why is high risk left out? | A finding missed there costs the most, so it keeps one reader with one task. |
| Why may `none` not waive the security reviewer on high risk? | The low- and medium-risk tasks gave up their own pass on the promise that the high-risk ones keep theirs. |
| Why may only two added roles combine? | `security-reviewer` and `test-reviewer` read changes in the same way for every task. `db-reviewer` judges changes that are hard to undo, and the scripts cannot know how a project's own role works. |
| Why one documentation pass per pull request? | The documents are read at the pull request; a pass per batch rewrote the same ones several times. The documenter gets a prepared list (`batch.sh docs`) and does not search the repository. |
| Why are the settings not applied on upgrade? | They relax a gate. Only the project's owner may decide that. |

### Design decision: one final check per pull request, on an integration branch

With `REVIEW_GRANULARITY="final_check"` the combined code review above is replaced by one check at the
end: each change is reviewed once, and one reviewer compares the whole pull request with its criteria.

| Question | Answer |
|---|---|
| Why a check against the criteria at the end? | Reviews per task or per batch ask "is this code good?". They do not ask whether everything the features promised is in the merged result. A criterion lost between tasks, or built differently, was found only by the user. |
| Why an integration branch? | Without a review before `done`, merging into the user's branch would put unchecked code there. The integration branch holds the merged work until the check passes; the user's branch then moves once, by fast-forward, to a commit whose tests passed. |
| Why does the final check replace the combined code review, and not add to it? | Two code reviews of the same low-risk change cost twice and find mostly the same things. The combined security and test reports stay, because they ask other questions. |
| Why does high risk keep its own reviews? | As above: a missed finding there costs the most. The final check names those tasks and does not repeat their security review. |
| Why a fix-only re-review? | A finding is one criterion. The reviewer sees that finding, the fix diff and the affected tests, not the whole pull request again. The full tests run once, at `close --pr`, on the exact commit the user's branch takes. |
| Why a limit on fix rounds? | Two failed fixes of one criterion mean the criterion or the approach is wrong; the user decides, as with `MAX_ATTEMPTS`. |
| Why must the user accept a difference? | MISSING or DIFFERENT means the product is not what was asked. Only the person who asked can say that it is fine. |
| Why are automatic checks only proposed? | A check that runs at every `done` can block all work. The AI drafts it; the user approves it. |
| Why are tokens recorded by hand? | The scripts cannot see the AI tool's usage. The leader records what the tool shows; nothing is estimated. |
| Why opt-in on upgrade? | It changes where `done` merges and when the user's branch moves. New installs have it; an upgraded project turns it on between batches. |

### Crash recovery (1.8.2)

No gate changed, and nothing is committed on its own (no work-in-progress commits on `check`).

| Part | How |
|---|---|
| Whole-file writes | `put_text` (`lib.sh`) writes a temporary file in the same folder, flushes it to the disk (`dd conv=fsync`; `sync <file>` is refused in Git Bash, and a rename without a flush can still leave an empty file), then renames it over the target, trying again while a reader or an antivirus holds it. On failure the old file stays. Used for `features.json`, `current.md`, `current_<id>.md`, `start_<id>`, `.batch`, `integration.tsv` and `timing.tsv` |
| `timing.tsv` | Test runs end outside the state lock, several at once, so its rewrite has its own short lock (`timing.tsv.lock.1`) |
| `features.json` | An empty or cut-off file is refused by every command, with the git command to restore it. Before, it read as "no features", and the next `add` started again at F001. `write_features` also refuses a write with fewer features than the file has |
| `progress/.active` | "epoch pid runtime". The pid belongs to one harness command, which ends seconds later while its session works on, so a dead pid alone is not a dead session. `init.sh` removes the stamp when it is from before the machine started, or when its owner is dead and it is older than `ACTIVE_MINUTES` |
| Machine start | Git Bash passes it to the scripts in WSL as `HX_BOOT` (WSL knows only when its own VM started) |
| Briefing | A RECOVERY section, before the tests: each `index.lock` git left (exact path, never deleted) and each feature in progress with uncommitted files, with its resume command. Nothing is printed when there is nothing to recover |
| `doctor.sh --recover` | Checks `features.json`, clears locks, takeover guards and temporary files whose owner is gone, compares the start records with `features.json`, and prints the resume command of every feature in progress. Exit 1 when a problem is left. Plain `doctor.sh` stays read-only |

### Shared pieces and code hygiene (1.9.0)

No gate changed. The rules are in the role files; the scripts only carry information.

| Part | How |
|---|---|
| `Reuse:` | The scout lists what exists already (`path:line`, name, call it or which value becomes a parameter). `batch.sh plan` copies the list as written into the task's section (`_reuse_lines`). It is read for nothing else: a path there widens no fence, raises no risk and keeps no two tasks apart. A report without the line is valid |
| Rule of 2-3, dead code | `implementer.md` and `reviewer.md`, section "Shared pieces and dead code". The reviewer judges only what the change added or left behind. Access checks, tenant filters, money rules and migrations that ran are not merged or removed in passing; a test is never deleted for it |
| `Cleanup:` | The implementer's list of what waits. The leader recommends one cleanup feature at the end of a batch, because a refactor of a shared file would collide with the other running tasks |
| `HYGIENE_CMD` | `hygiene_run` (`lib.sh`), called by `feature.sh ready` after every check passed and by `batch.sh final`. The last 40 lines go to `diffsum_<id>.md` or the screen; timed as `hygiene`. Exit codes refuse nothing, a tool that is not there (126, 127) is skipped, and only a command that changes files is refused, because nobody reviewed those changes. It is not in the checksum of a ready record |

Why a report and not a gate: `knip` exits 1 for any finding, old ones included, so as a gate it would stop every feature of a project
that has some. A project that is clean can put the command in `PRE_REVIEW_COMMAND`.

## 6. Tested on 2026-12-12 (Windows 11; Git Bash, PowerShell, cmd; throwaway fixture projects)

| Area | Result |
|---|---|
| Install into existing git project with its own `AGENTS.md` (no final newline) and `CLAUDE.md` | Only the two blocks and `harness/` added |
| Second install run | "Nothing to change" |
| Uninstall after install | `git status` empty; files byte-identical to before |
| Empty folder | Refused without `--git-init`; with it, installs and reports READY |
| Parent folder, main folder, foreign `harness/` folder | Each refused with a reason |
| Upgrade | Replaced a modified `init.sh`, kept a modified `roles/leader.md` |
| Hooks install | Created when absent; existing `settings.json` left untouched, with a note |
| `init.sh` | Passing, failing, `KNOWN_RED`, empty test command, CRLF `config.sh`, malformed `features.json` |
| Feature cycle | add, start, refused done (no review, REJECT, failing tests), done, rollback with stash |
| Lessons | Duplicate rejected; `--global`; search |
| Sync | `--global` promoted; lesson repeated in two projects promoted; pushed to all; second run changes nothing; global skill copied |
| Status, report | Correct for three projects; `--today`, `--yesterday`, `--days` |
| Stop hook | `{}` + exit 0 when green or when no feature is in progress; exit 2 three times when red, then lets go |
| Resume | With a feature in progress and tests red, `init.sh` still prints the briefing and READY, telling the AI to resume or roll back |
| Real-machine conditions | Paths with spaces, a project name containing `&`, git `core.autocrlf=true`, wipe and re-checkout, then install again: "Nothing to change" |
| Parent layout | Main harness as the parent folder of the projects: installs, registry (`./name`), sync, status, report |
| Secrets hook | 16 sample payloads: `.env` reads blocked, `.env.example` allowed, `rm -rf src` blocked, `rm -rf dist node_modules` allowed |
| `.cmd` wrappers | `init.cmd`, `hx.cmd`, `hm.cmd` from PowerShell and cmd, including arguments with spaces |
| 1.1.0 upgrade | A 1.0.0 project with a feature in progress upgraded with `install-all`: block replaced, scripts updated, roles and docs kept, feature still in progress |
| Lesson gate | REJECT blocks `done`; rollback blocks every `start`; a duplicate lesson does not clear it; a new one does; shown in the briefing |
| Review gate | Hand-written APPROVE refused; only `feature.sh review` counts; second REJECT advises rollback |
| Curate | Show, plan, apply (exit 3 without `--yes`), merge, reword, drop; bad proposals rejected before any change; retired text refused by `learn.sh`; ids not reused |
| Brain curate + sync | Retire and reword in the brain, then sync: 0 promoted, no duplicate, new copy pushed to projects |
| Scorecard | Per project and across projects; first-pass counted only for features started on 1.1.0 |
| Folder of projects | `scan`, `install-all` plan and apply, `--skip`; non-git, empty, dirty and skipped folders untouched; `brain/INDEX.md` written |
| 1.2.0 upgrade | Two 1.1.0 projects (one with a feature in progress) upgraded with `install-all --only`: feature kept in progress; done then refused for no review, then no docs record; new docs created; doctor flags them missing from the old `docs/index.md` |
| Docs gate | Naming an unchanged or missing document refused; after editing, accepted; done appends to `requirements.md` |
| Loop limits | Same failure three times: NO PROGRESS then waits on the user; `MAX_ATTEMPTS=2` reached: waits on the user; check and done refuse while waiting; the stop hook allows; answer goes to `decisions.md` and resets attempts; OVER BUDGET shown with a 30-hour-old start |
| Dependencies | `--after` with an unknown id refused; `next` skips a feature waiting on its dependency or on a question; `start` refuses |
| Catalog | Project add (duplicate refused), sync dry-run changes nothing, sync collects into `brain/catalog.md`, main `catalog add`, pushed to 1.2.0 projects only, `pending` and `decide`, doctor warns while undecided, new install copies it and the Kickoff notice counts it |
| Session lock | With a recent heartbeat: install dry-run warns, install, uninstall, scan and install-all refuse or skip; `--force-active` proceeds; the installer's own health check writes no heartbeat |
| Dashboard data | `status.sh --json` (project and main), `skills.sh --json` parsed by PowerShell `ConvertFrom-Json`, including a title with quotes and `C:\\` |
| Failure layers | `review ... REJECT ... graph`, `rollback ... graph`, escalation `loop`: counted by `score.sh` |
| After review fixes | Docs check before the first commit (checksum baseline): unchanged refused, edited and new files accepted; `check` with `KNOWN_RED=yes` counts no attempts; JSON `path` is `C:/...`; scorecard, report, main learn, curate, sync, recall re-run after the changes |
| Role descriptions | Fresh install: no role warnings from `doctor.sh`; an unedited copy of `_template.md`: wrong name and missing index row reported; a project upgraded from 1.1.0: its three old role files reported for missing front matter ; doctor also flags leftover template text, and a skill without front matter or index row; the add-role skill is listed by `skills.sh` |
| Upgrade refresh (1.2.2) | Untouched reviewer and implementer refreshed (a CRLF copy counts as untouched); edited leader kept and listed; package index row merged while the project's own row stays; dry run changes nothing; second run "Nothing to change" after install and after upgrade |
| role.sh | Refuses bad name, reserved name, existing role, short description, description with ": ", short trigger, bad skill name; writes role, index row, skill skeleton and row, sub-agent (with CLAUDECODE=1; none with --no-subagent); doctor flags TODOs until filled, a mismatched sub-agent, a duplicate trigger, a name shared with a global skill |
| Upgrade notice | Briefing shows UPGRADE AVAILABLE and status --json has upgrade_available when the main package is newer |
| Roles gate (1.2.3) | Inactive without added roles; refused: no roles record, core or unknown role named, no report, FINDINGS, report older than start, report older than impl; PASS (also bold `**Verdict: PASS**`) accepted; `--always` role required after `roles none`; reports archived on done (path with spaces) |
| State lock | Five parallel `feature.sh add` calls: all five features recorded; a stale lock (dead pid) taken over |
| Arbiter (1.2.4) | No added roles + arbiter shipped: done works; unknown kind refused; security kind to the user; second open dispute refused; done refused while open; ruling without a Ruling line refused; ruling without evidence and the third dispute go to the user; ruling B with file:line recorded in decisions.md; dispute archived on done; 1.2.3 to 1.2.4 upgrade applied (leader refreshed, arbiter row merged) |
| Models per agent | `role.sh subagent --all` writes arbiter `model: opus`; `--model haiku` in role and sub-agent; `--model gpt4` refused; doctor flags a changed `ARBITER_MODEL` until `subagent` is rerun |
| skills.sh (1.2.5) | Overlap found (api-style + rest-errors, 45%); a gate-weakening line flagged; refused: dropping a shipped skill, missing proposed text, unknown skill, `|` in trigger, short trigger, skill in two proposals, unknown verb, a global skill, proposed text that weakens the gates; plan changes nothing; apply without --yes exits 3; MERGE + TRIGGER + DROP applied, index rows follow, old texts in memory/retired-skills, proposals archived, doctor clean; REWRITE of a shipped skill planned |
| Parallel (1.3.0) | Path with a space; two started, third refused; script run inside a worktree uses the main state; two features on different lines both merged after a clean sync; same line: done refused, sync conflict, done refused (unfinished merge, then until re-review), then merged; two done at once: one merged, the other refused then synced and merged; rollback keeps the work on a branch; stray report in the worktree and a branch changing features.json refused; status --json lists in_progress; PARALLEL=1 gate suite unchanged; 1.2.5 to 1.3.0 upgrade with a feature in progress finished it |
| Team mode (1.4.0) | Tested on 2026-12-14 by `tests/team-mode.sh` (22 sections, 480 checks, all passing). PARALLEL=1 keeps the 1.3.0 cycle, questions and loop limits, and its briefing asks for no team-mode helpers; a PARALLEL=3 batch in worktrees with sync, done and rollback; the model ladder and its step-ups; test slots (a run with no free slot is never an attempt, a refusal or a wait at session start); scouts, plan and check (fences, shared names, a high-risk task runs alone, scout reports in other forms read the same, a missing or unreadable Risk refused); a parked task holds no seat; a task in a freed seat stays in the batch; a rename counts both its paths; the documentation pass gets each task's own documents, never commits instruction or agent files, and asks again for documents left to a pass that ended; doctor wants folders to end in /; a 1.3.0 project with a real project's shape upgraded with a feature in progress. Each of the 11 review-fix sections failed on the code before its fix (54 checks) and passes after |
| 1.5.0 | Tested on 2026-12-15 and 16 with `tests/team-mode.sh` (31 sections, 841 checks) on Windows Git Bash 5.2, run as four groups: 839 passed. The other two, in section 4, failed because the fixture held a test slot for only 4 seconds on a very slow machine; the fixture now holds it until released, and section 4 passes (18 of 18, run alone). On Linux (WSL, bash 5.0) 840 of 841 pass; the other check needs the Windows tool `cygpath`. New sections 23 to 31: serial resources queue while shared files and unknown names block; an older `SHARED` is sorted and settings missing from an older config.sh keep team mode off; `feature.sh serial` (one run at a time, exit codes, nested calls, dead owners, a busy resource inside the tests is no attempt); the rung of every helper; one high-risk task beside low ones only; specialists called for by the changed files, and a `none` record that covers only the roles matched at that moment; a 1.4.0 project upgraded by dry run and `--yes`, with and without the profile; own settings and roles win. The profile install was also run through `hm.cmd`. Not run: macOS and bash 3.2 |
| 1.5.0, lean reviews | Tested on 2026-12-16 with `tests/team-mode.sh` (35 sections, 1112 checks). Linux (WSL, bash 5.0), all sections: 1111 pass; the other check needs the Windows tool `cygpath`. Windows Git Bash, only the new and affected sections (4, 10, 24, 30 to 35): 388 of 388; the other sections were not rerun there for this change. Sections 1 to 31 run with the old setting values. New sections: 32 combined security and test reports (high risk, a task not in `Covers:`, a stale report, FINDINGS, documents and styles only, a solo feature raised to high by its changed files); 33 one APPROVE for several tasks, a refused list records nothing, a risk raised or a fix made after it, and the checks of `close`; 34 one documentation pass for several batches; 35 a project on the first 1.5.0 build keeps its `config.sh` and gates until the three lines are added. Not run: macOS and bash 3.2 |
| 1.5.0, final check | Tested on 2026-12-17 with `tests/team-mode.sh` (41 sections, 1375 checks). Linux (WSL, bash 5.0), all sections: 1374 pass; the other check needs the Windows tool `cygpath`. Windows Git Bash, only the new and affected sections (4, 10, 24, 32 to 41): no failing check in any of them (sections 35, 40 and 41: 87 of 87; the runs of the others were stopped after their sections had finished, so they printed no total; three checks of section 37 and 38 first failed in the test helper, fixed and rerun); the other sections were not rerun there for this change. New sections 36 to 41 cover the integration branch, `done` without a code review for low and medium tasks, the final report and its refusals, the user's acceptance, `fix`/`fixed`/`refix` and `MAX_FIX_ROUNDS`, root-cause lessons and approved checks, token and escaped-defect records, `score.sh --batches`, and the older modes unchanged. Not run: macOS, bash 3.2, a real AI session. |
| 1.6.0 | Tested on 2026-12-18 with `tests/team-mode.sh` (43 sections, 1466 checks; commit ff09ee1). Linux (WSL, bash 5.0), all sections: 1465 pass; the other check needs the Windows tool `cygpath`. New sections 43 (all tasks high risk: no combined final check, no second test run on the tested commit, a sync or a commit by hand brings the check back, a high-risk task without its own security-reviewer PASS is not exempt, approved checks still run) and 44 (a low-risk task, or a risk raised later, keeps the report). `tests/windows.sh` on Windows Git Bash: 14 of 14. |
| 1.7.0 | Tested on 2026-12-18 with `tests/team-mode.sh` (49 sections, 1578 checks). Linux (WSL Ubuntu, bash 5.0), all sections: 1577 pass; the other check needs the Windows tool `cygpath`. New sections 45 (timing), 46 (the pre-review gate), 47 (QUICK_TEST_COMMAND), 48 (lanes) and 49 (WSL route helpers and the fallback to Git Bash). `tests/windows.sh` on Windows 11 with Git Bash and WSL (Ubuntu 20.04): 24 of 24 in 44 s. Its new steps check both routes: a command run through WSL still runs in Git Bash with the Windows git; its exit code, an empty argument and one with spaces and "&" come back unchanged; messages show `C:/` paths; a hook started by a Windows path blocks in WSL; a stop ends the Windows test process; and `status --json` is the same in both routes. Measured on this PC, the same seven steps took 24 s in Git Bash and 6 s through WSL (`doctor` alone 12 s and 1 s). A force-kill of the Windows process tree can leave a project command running in both routes: Git Bash detaches what it runs. |
| `install-main` (1.7.0) | Tested on 2026-12-19 with `tests/team-mode.sh` (50 sections, 1651 checks). Linux (WSL Ubuntu 24.04, bash 5.2), all sections in one run: 1650 pass; the other check needs the Windows tool `cygpath`. New section 50: a new folder, nothing of the source's brain or local settings copied, an upgrade with the brain byte for byte the same and replaced files saved, no downgrade, the guard for a folder of projects and its override, refusals on top of a project or other files, and `scan`, `install-all` and `install` leaving a Main Orchestrator alone. `tests/windows.sh` on Windows 11: 40 of 40 in 65 s; its new step 4c runs `install-main` through `hm.cmd` with Windows paths, spaces, "&" and another letter case. The wizard screens were not run with a real AI. |
| 1.8.0 | Tested on 2026-12-20 with `tests/team-mode.sh` (55 sections, 1881 checks). Linux (WSL Ubuntu 24.04, bash 5.2), all sections: 1880 pass; the other check needs the Windows tool `cygpath`. New sections 51 (both check files, merged by cause, protected, an upgrade during a feature), 52 (scopes, `approve --global`, `dismiss`), 53 (proposals at close, the checks before the documenter), 54 (the integration branch is kept while work hangs on it; `cleanup`) and 55 (`sync` promotion and `sync-all` with one idle project and one of each busy kind). `tests/windows.sh` on Windows 11: 48 of 48 in 121 s. Not run: macOS and bash 3.2; whether a real AI asks for every proposal at close. |
| 1.8.1 | Tested on 2026-12-21 with `tests/team-mode.sh` (56 sections, 1936 checks). Linux (WSL Ubuntu), all sections: 1935 pass; the other check (`status --json parses (PowerShell)`) needs the Windows tool `cygpath`, as in 1.8.0. New section 56 (starting rungs by position, a ladder without haiku or sonnet names, the low-risk step-up with `DECIDE="user"`, pre-scoped specs, `plan --no-scout`, tips that are not warnings). `tests/windows.sh` on Windows 11: 50 of 50 in 128 s. Not run: macOS and bash 3.2; an upgrade of a real 1.8.0 project; token savings on a real batch (`score.sh --batches`). |
| 1.8.2, crash recovery | Tested on 2026-12-26 with `tests/team-mode.sh` (57 sections, 2043 checks). Linux (WSL Ubuntu), all sections: 2042 pass; the other check (`status --json parses (PowerShell)`) needs the Windows tool `cygpath`, and fails the same way on `main`. New section 59: a write killed before its rename, a target that is held, parallel `timing.tsv` rows, an empty and a cut-off `features.json`, the stamp of a live, an old and a pre-restart session, git locks named and kept, the resume command, `doctor.sh --recover` with dead, live and foreign locks. `tests/windows.sh` on Windows 11: 58 of 58 in 302 s (new step 6b, both routes). Not run: a real power cut, macOS |
| 1.9.0 | Tested on 2026-12-27 with `tests/team-mode.sh` (58 sections, 2104 checks). Linux (WSL Ubuntu), all sections: 2103 pass; the other check (`status --json parses (PowerShell)`) needs the Windows tool `cygpath`, as before. New section 60: `HYGIENE_CMD` not set, blank, passing, reporting, not installed, printing 500 lines and changing files; a failing required check still refuses; `Reuse:` in the plan with the fence, risk and batching unchanged; the report of `batch.sh final`. `tests/windows.sh` on Windows 11: 63 of 63. In a clone, set the scripts executable first (`chmod +x`): git tracks them as 100644, and section 50 checks that `install-main` keeps the bit. Not run: `knip` and `jscpd` themselves, whether a real AI follows the new role rules, macOS and bash 3.2 |

One defect found and fixed during testing: `grep -iF` crashes in the grep shipped with this
Git for Windows (3.0), so `recall.sh` uses `awk` instead.

One regression found and fixed while testing 1.4.0: after the review fixes, `batch.sh status` exited 1
when no finished task had left a report; the full suite caught it and it was fixed before the merge.

## 7. Not tested (`UNVERIFIED`)

- The hooks running inside Claude Code and Codex. They were tested by piping sample payloads
  built from the vendors' documented formats. In particular: whether Codex on Windows runs
  `commandWindows` from the project root, and that Codex treats exit 2 from `Stop` as Claude Code does.
- That each AI tool actually loads the `AGENTS.md` block (INSTALL.md step G3 checks this per tool).
- That the HTML comment markers are harmless in every tool.
- macOS (the scripts avoid GNU-only options, but were run only in Git Bash and on Linux in WSL).
- A real AI following the 1.2.0 steps: keeping the docs current, using `check`, `ask`, `docs`, and the catalog at a Kickoff.
- A dashboard built on the JSON (none exists yet).
- Antigravity CLI and Gemini CLI: no hook support is shipped for them; they get the `AGENTS.md` protocol only.
- Team mode with a real AI (1.4.0): the leader following the batch cycle, the scouts' accuracy,
  the model and effort passed to each sub-agent, and `AGENTS_AT_ONCE` kept. The scripts print the
  model; no script can see which model ran.
- The 1.5.0 parts with a real AI: whether the leader sends every command that uses a serial resource
  through `feature.sh serial`, and how good the specialists' and the sanity checker's findings are.
- Combined reviews with a real AI: whether one reader of several tasks finds as much as one reader per
  task, whether the last task is synced for the joint test run, and whether the documenter stays within
  the output of `batch.sh docs`.
- The final check with a real AI: whether one reviewer finds every lost or changed criterion in a whole
  pull request, whether its evidence is right (the script checks the form, not the truth), and whether
  the leader records tokens and asks the user before an acceptance.

## 8. Known limits

- `features.json` must stay in the one-line-per-feature form; `init.sh` refuses to start if it
  does not, and says how to fix it.
- The secrets hook reads JSON with `sed`. It is a guardrail, not a security boundary.
- `events.log` is local to one machine (not committed). `history.md` and `lessons.md` are committed.
- A lesson is matched for duplication by exact text, so two differently worded versions of the
  same lesson are both kept.
- `KNOWN_RED` is all-or-nothing: it cannot tell old failures from new ones.
- The docs gate proves a named document changed, not that the change is right; the reviewer judges that.
- The session lock only sees sessions that ran a harness command in the last `ACTIVE_MINUTES`, and
  only in projects already on 1.2.0.
- `progress/scores.tsv`, `events.log`, `history.md` and the lessons are still appended to: a power cut cannot empty them, but
  can cut off their last line.
- Crash recovery: a lock of the other runtime (Git Bash or WSL) is cleared only when it is older than the machine's start;
  otherwise it is named and kept. Outside Windows the machine's start is not used for locks, so there a stale lock whose
  pid is in use again is also kept and named.
- A test command that prints nothing on failure gives every failure the same signature, so the
  no-progress rule fires after three failures.
- Wall-clock budget counts nights and weekends; it is a warning, not a gate.
- A fence is a list of paths. Two tasks that change behaviour through different files (a shared
  interface, a database table) are not seen as overlapping; the leader's briefs, `SHARED_FILES` and the
  reviews guard that.
- `feature.sh serial` protects only commands run through it. A `TEST_COMMAND` that uses one database or
  port still needs `TESTS_AT_ONCE=1`.
- A `SHARED` name from 1.4.0 that becomes a serial resource no longer keeps two tasks in different
  batches; their commands must queue instead.
- A `paths:` line matches file names, not meaning: a database change in a file it does not cover calls no
  `db-reviewer`. A role waived with `none "why"` is not run; the reason is on the record.
- A low-risk rating now also lets a task run beside a high-risk one, and with lean reviews a low or medium
  rating means no security pass of its own, so a wrong rating costs more than before; `HIGH_RISK` is the
  guard. `doctor.sh` does not warn when it is empty.
- A `Covers:` line says what the role claims to have read; no script can see whether it did.
- With `DOC_PASS_MODE="per_pr"` the documents lag behind the code until `batch.sh close --pr`. The harness
  shows that the pass is due but cannot stop a pull request opened without it.
- In final-check mode a low- or medium-risk task's code is read by a reviewer only at the end of the
  pull request. The integration branch keeps it off the user's branch until then, but tasks of later
  batches are built on top of it.
- A fix after the final check gets no security review by script; the leader's role sends one that
  touches `HIGH_RISK` to the security-reviewer.
- `batch.sh accept` and `learn.sh check approve` cannot tell the user from the AI; the role files are
  the guard.
- Test slots count only runs started by the harness (`check`, `done`, `test`, `init.sh`); a test
  the AI runs directly takes no slot.
- A scout that rates a task too low is caught by `HIGH_RISK`, a later `feature.sh risk`, and the
  reviewers, not by the plan.
