# Team mode (harness 1.4.0): design

Status: approved by the user on 2026-12-14 (choices 1A 2A 3A 4A, upgrade ExampleApp while its
window is idle). Builder: the main harness AI. The user asked not to be asked anything further;
open points are settled with the advisor and marked "(builder's call)".

## 1. Intent

The user wants the leader to work like a team lead:

1. Read-only **scouts** (up to 5 at once) read the code for each ready task and say what it will
   touch, so the leader knows which tasks can run side by side without colliding.
2. A written **batch plan**, the team's implementation spec, tells each helper what it owns.
3. **Builders** work at the same time, each in its own sandbox (git worktree).
4. The finished work is **merged** back one task at a time, each re-tested on top of the last.
5. Each task gets its own **checkers** (security and other added roles) and **reviewer**, run in
   parallel across tasks.
6. After each batch, one **documentation pass** updates every shared document.
7. The leader picks a **model and effort** per helper by the task's risk, cheap first, and
   **steps up** after a failed round.
8. Decisions that used to stop for the user go to a stronger-model **advisor** (the arbiter);
   only what the user's own rules reserve waits for them, and it never stops the batch.

Why: finish batches of work faster, with each task still fully checked (quality, security),
cheaper models where mistakes are cheap, and risky work held back to run alone.

## 2. Goals, non-goals, anti-goals

Goals
- Team mode works in any project with `PARALLEL` above 1; ExampleApp turns it on with 3.
- Every collision rule that can be checked by a script is checked by a script (poka-yoke).
- A project upgraded from 1.3.0 with a feature in progress finishes that feature normally.

Non-goals
- Cloud sandboxes (they send project code to an outside service).
- Claude Code's own `isolation: worktree` (it lives under `.claude/worktrees/`, branches from
  the default branch and is swept on its own schedule; the harness's gates need its own layout).
- Running database, pgTAP or e2e suites in parallel: a shared resource is used by one task at a time.
- Pushing to a remote; merging pull requests.

Anti-goals (a failure even if it works)
- Team mode makes a single task slower than today. (One ready task runs "solo", the 1.3.0 way.)
- An AI waives a security or data finding. (Never: it is fixed, or the task is parked.)
- An AI runs anything a project rule reserves for the user (for ExampleApp: resetting,
  re-seeding or emptying a database on the user's PC).
- `PARALLEL=1` behaves differently from 1.3.0.
- Any existing gate (review, docs, roles, lessons, loop limits, fast-forward only) is bypassed.

## 3. Constraints

- Shell only (Git Bash on Windows; bash 3 compatible; no GNU-only options; no `grep -iF`).
- `features.json` keeps its one-line-per-feature form; state files change only through scripts.
- Upgrades replace harness-owned files, refresh untouched seeded files, merge index rows, never
  touch `config.sh`, `features.json`, `progress/`, `memory/`. Seeded `docs/*` are **not**
  refreshed while a feature is in progress, so new rules go in roles and the AGENTS block.
- Sub-agents are a Claude Code feature; other tools follow the roles in turn. Claude Code docs
  (fetched 2026-12-14): at least 20 sub-agents may run at once; a sub-agent starts in the main
  session's folder; `model` and `effort` can be set per agent file and per launch.
- ExampleApp rules: pgTAP, e2e and copy tests never on the PC without the user's yes per run;
  module SQL changes regenerate `supabase/migrations/` (shared generated files); one scratch lane.

## 4. Approaches considered

| Part | Considered | Picked | Why |
|---|---|---|---|
| Collision check | (a) scouts predict, a script compares, fences enforce; (b) no prediction, git finds conflicts at sync; (c) areas tagged by hand on each feature | (a) | (b) throws work away and forces re-reviews; (c) changes the features.json format and whoever adds a task rarely knows its files |
| Docs | (a) documentation pass after each batch; (b) each builder updates every document | (a) (user 3A) | (b) makes parallel tasks clash in shared documents |
| Models | (a) a ladder of model:effort rungs by risk, with step-ups; (b) one model, effort only | (a) (user 4A) | The ladder is a setting: a project can set rungs of one model to get (b) |
| Who decides | (a) the arbiter decides technical and planning questions, reserved kinds go to the user and park the task; (b) the user approves risky tasks; (c) the user approves every plan | (a) (user 2A) | The user asked for no interruptions |
| Parallel count | 3 / 5 / reading only | 3 for ExampleApp (user 1A) | Shared database files and one e2e lane cap real parallelism there |

## 5. Design

### 5.1 Settings (`config.sh`; defaults in `lib.sh`, so an older `config.sh` keeps working)

| Setting | Default | Meaning |
|---|---|---|
| `PARALLEL` | 1 | Existing. Above 1 = team mode. |
| `AGENTS_AT_ONCE` | 5 | Most helpers the leader runs at the same time (rule for the leader; not enforceable by script). |
| `TESTS_AT_ONCE` | 1 | Team mode: test runs at the same time across all features; others wait for a slot. |
| `TEST_WAIT` | 1800 | Seconds a test run waits for a free slot before giving up (not an attempt). |
| `SHARED` | "" | Paths (a trailing `/` = folder) and resource names (no `/` or `.`) that two tasks of one batch may never both claim. ExampleApp: lockfile, generated database folders, `e2e-lane`, ... |
| `MODEL_LADDER` | `haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh` | Rungs, cheapest first. A rung is `model:effort` (effort may be empty). |
| `DECIDE` | `user` | `advisor` = technical and planning questions go to the arbiter; loop limits step up before parking; only reserved kinds wait on the user. |
| `DOC_PATHS` | `*.md docs/` | What the documentation pass may change (patterns: `*.ext` or a folder). |
| `HIGH_RISK` | "" | Paths (same matching as `SHARED`) that make a task high risk when its fence or its scout's Touches reach them, whatever the scout said (ExampleApp: tenant isolation, permissions, auth). |

### 5.2 New roles (shipped, part of the core: `ROLES_CORE` gains `scout documenter`)

- **scout** (read-only). One per ready task. Reads the feature, the docs index, conventions and
  `SHARED`; finds where the change goes; writes `progress/scout_<id>.md` in a fixed form:

      # Scout: F017 — title
      Risk: low|medium|high — why
      Size: small|medium|large
      Touches:
      - path/or/folder/
      Docs:
      - harness/docs/specs/F017.md
      Shared: pnpm-lock.yaml e2e-lane
      Questions: none | the business rule that is missing

  Risk is **high** when the task changes how access is decided or enforced (login, sessions,
  permissions, tenant isolation), money, the database schema, or deletes data; **medium** when
  it changes behaviour on existing, already guarded paths; **low** for text, styling, docs, tests
  and refactors covered by tests. When the scout cannot tell what the task touches, it says so
  under Questions and the task waits for a clearer brief. A change that regenerates a shared
  file (for ExampleApp: module SQL regenerates `supabase/migrations/`) lists that file under
  Touches. The latest report counts; a second scout run for the same task uses the next rung
  (leader rule, UNVERIFIED: no script can tell which model wrote a report).
- **documenter** (writes documents only). Runs once per batch after every task is merged:
  applies the "Docs to update" lists of the batch's implementer reports and the other roles'
  reports (for ExampleApp: the security reviewer's baseline rows), follows the project's own
  document rules (for ExampleApp: `INDEX.md`, traceability), checks each statement against
  the merged code, runs `doctor.sh`, writes `progress/documenter_<batch>.md` ending with
  `Verdict: PASS` or `Verdict: FINDINGS (n)`.

### 5.3 The batch cycle (`bin/batch.sh`, new; leader.md "Team mode")

| Step | Command | What the script guarantees |
|---|---|---|
| 0 | `batch.sh` | Shows team settings, the open batch, ready tasks and their scout reports. Fewer than 2 ready tasks: "run it solo". |
| 1 | `batch.sh scouts` | Lists ready tasks without a scout report, the scout model, and `SHARED`. The leader runs the scouts, up to `AGENTS_AT_ONCE` at once. |
| 2 | `batch.sh plan` | Writes `progress/batch.md` from the scout reports by a fixed rule: features in list order; a task with no report, with scout questions, waiting on the user or after an unfinished one goes to "Later"; a task whose claims overlap a taken task's goes to "Later"; stop at `PARALLEL`. High-risk tasks are planned last (the user's "risky work later, in a small batch"): only when no other task is ready, and then one alone. One task only: no plan, "start it solo". |
| 3 | (leader edits) | Adds a brief per task (what to build, interfaces, what not to touch), may move tasks to Later or narrow fences. |
| 4 | `batch.sh check` | Refuses unless: every task exists and is pending (or in progress or done in this batch), not waiting, its dependencies are done and none depends on another task of the batch; has a scout report; has a fence that covers its scout's Touches, the files its parked branch already changed, and no harness state; no two unfinished tasks' claims overlap (fence paths overlap when equal or one is inside the other; a fence path inside a `SHARED` path claims that path; the scout's Shared tokens always count, and two tasks may not share one); a high-risk task is the only unfinished task; at most `PARALLEL` unfinished tasks; no task in progress outside the batch; no earlier batch still open; no task added once one of the batch is done. Records the batch id and the plan's checksum. |
| 5 | `feature.sh start <id>` | Team mode: needs a checked batch listing the id with an unchanged plan; or, with no batch open and nothing in progress, starts it solo. A solo feature blocks batches until it is done. |
| 6 | build | One implementer per task, in its worktree, given its plan section and `feature.sh where`. |
| 7 | `feature.sh test <id>` | Reviewers and checkers run the tests here: in the feature's folder, in a test slot, never counted as an attempt. |
| 8 | `feature.sh docs <id> batch "..."` | New kind: the shared-document changes are left to the documentation pass. Only for a task of the open batch. |
| 9 | `feature.sh done <id>` | Also refuses a batch task whose branch changed a file outside its fence ("amend the fence in batch.md, then batch.sh check again", which re-checks it against the other tasks). |
| 10 | documenter, then `batch.sh close` | Refuses while a task of the batch is in progress (a parked task does not count: it is pending again, section 5.7), while the documenter's PASS report is missing or older than the last task finished, or while a document a task left to the pass (`docs <id> batch`) has not changed since the batch was checked and the report has no `Unchanged: <document> — why` line for it. Commits the documentation pass (only files matching `DOC_PATHS`; anything else is refused and listed), archives the plan, records the close. |

Tasks are not added to a batch once one of its tasks is done; the next batch is planned after
`close`. (builder's call: it guarantees a documentation pass after every batch.)

### 5.4 Tests one at a time

`run_tests` takes a slot (`progress/.testslot.<n>`, owner pid, like the state lock) when
`PARALLEL` is above 1: at most `TESTS_AT_ONCE` runs of the test command at once across
`check`, `done`, `test` and the health check. A dead owner's slot is taken over. Waiting past
`TEST_WAIT` gives up without counting an attempt. The stop hook does not wait: with no free slot it
lets the turn end.

### 5.5 Models, effort and step-ups

`feature.sh model <id> <role>` prints the model and effort for a helper:

| Role | Rung |
|---|---|
| scout | 1 |
| documenter | 2 |
| implementer | by risk: low 2, medium 3, high 4; plus one per step-up; capped at the top |
| reviewer | the implementer's rung, at least 3 |
| added roles | the reviewer's rung, at least the rung of the role's own `model:` (security stays on Opus) |
| arbiter | `ARBITER_MODEL` / `ARBITER_EFFORT` as today |

Risk is the highest of: the latest scout report, the task's `Risk:` line in the plan, the last
`feature.sh risk <id> low|medium|high "why"`, and high when its fence or Touches reach a
`HIGH_RISK` path; medium when none is recorded. One function gives it to the plan, `check`, the
alone rule and `model`, so the leader can raise risk at any time and lower it only by a new scout
report (Shared tokens likewise only grow). A high-risk task can be finished only while no other
task is running (refused otherwise: finish or park the others, or park it). Step-ups since the start: every REJECT, every `feature.sh stepup <id> "why"`
(the leader, after FINDINGS or a builder that handed back without a pass), and, with
`DECIDE=advisor`, the attempt limit or the same failure three times: the task steps up (attempts
reset) instead of waiting on the user, until the top rung; there it waits on the user as today.
The leader passes model and effort when it starts the helper (Claude Code); other tools ignore it.

### 5.6 Decisions with `DECIDE=advisor`

- `feature.sh ask <id> <kind> "question"` must name a reserved kind (`security data money
  compliance permissions business irreversible`); a technical or planning question is refused
  with the arbiter command to use instead (`feature.sh arbitrate <id> technical "option A ...,
  option B ..."`). With `DECIDE=user`, `ask <id> "question"` works as before.
- A task that waits on the user is parked (section 5.7): the other tasks go on; the leader reports
  what waits at the end of the batch.
- Security and data findings are fixed or parked; the leader never waives them (unchanged).
- The batch plan needs no approval; the script check replaces it.

### 5.7 Parking (a task that waits on the user)

When a feature that has its own worktree comes to wait on the user (by `ask`, an escalation from
`check` or `done`, `arbitrate` to the user, or an escalated `ruling`), the script parks it at once,
under the state lock (taken again where the caller did not hold it): its status goes back to
`pending` and `progress/parked_<id>` records why. Nothing else changes: the worktree, branch,
`start_<id>`, `current_<id>.md`, reports and every record since the start (verdict, docs and
roles records, rejects, disputes, step-ups) stay. A parked task holds no `PARALLEL` seat, no
fence and no alone rule, so the batch goes on; `check`, `docs`, `review` and `done` refuse it.
Once the user answers it is ready again and is planned like any task; `start <id>` resumes it:
re-attaches the worktree if it is gone (`git worktree add` without `-b`), writes a `resume` event
(attempts reset, nothing else), and tells the leader to `sync`. `rollback` also accepts a parked
task. A feature without a worktree (every `PARALLEL=1` project, and a feature started in the main
folder before team mode) keeps the 1.3.0 behaviour: it waits while in progress.

### 5.8 Changes to existing parts

- `leader.md`: a "Team mode" section with the cycle; the model rule; the advisor rule; at most
  `AGENTS_AT_ONCE` helpers at once; one merged fix list per task.
- `implementer.md`: in a batch, change only files inside the fence; shared documents go under
  "Docs to update:" in `impl_<id>.md`; a needed file outside the fence: stop and report it.
- `reviewer.md`: run tests with `feature.sh test <id>`; in a batch, shared documents left to the
  documentation pass are not a REJECT if they are listed.
- `AGENTS.block.md`: short team-mode paragraph; `model`, `test`, `ask` kinds.
- `init.sh` briefing, `status.sh` (`--json` gains `team`), `doctor.sh` (settings valid),
  `score.sh` (step-ups, batches), `roles/index.md` rows, main `bin/status.sh` unchanged.
- Main harness: `INSTALL.md` (team mode section, "Upgrade to 1.4.0", sections U and W),
  `docs/LEAN-DESIGN.md`, `README.md`, the `/harness` menu ("Turn on team mode").
- `VERSION` 1.4.0, changed last.

### 5.9 ExampleApp (Phase 2)

Upgrade only if its window is still idle; F016 stays in progress (it was started in the main
folder, so batches wait until it is done: `start` already refuses that mix). Then: register the
new sub-agents (`role.sh subagent --all`); `config.sh`: `PARALLEL=3`, `TESTS_AT_ONCE=3` (22
cores, 68 GB; its test command uses no database), `WORKTREE_SETUP` installs packages, `SHARED`
from its rules (lockfile, generated database folders, `INDEX.md`, the e2e lane, others found),
`DECIDE=advisor`; the security reviewer writes baseline updates in its report during a batch
and the documenter applies them (one writer); doctor clean; harness documents updated; one
commit on main with only the upgraded files, no push. Before sign-off, check that its
`security-reviewer` runs for every task (`required: always`), as the user approved ("each task
gets its own reviewer and security reviewer"); a rung-1 scout that under-rates risk is caught
there, not by the risk floor.

## 6. Verification

A re-runnable fixture test, `tests/team-mode.sh` in the main harness, on throwaway git projects:
the 1.3.0 gate suite with `PARALLEL=1`; scouts list; plan grouping; every `check` refusal;
start inside and outside a batch; fence refusal and amend; docs `batch` record; test slots
serialise; model rungs and every step-up path; `ask` kinds under `advisor`; close gates and the
docs commit; carried parked task; upgrade of a 1.3.0 project shaped like ExampleApp (feature in
progress in the main folder, an added role, dirty state) then "Nothing to change"; `status
--json` parses. Not provable by script (UNVERIFIED until a real run): an AI following the cycle,
the scouts' accuracy, model and effort passed to sub-agents in a project session.

## 7. Left to the builder

File formats beyond the keys above, parser details, messages, the fixture layout, and the
wording of documents.
