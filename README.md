# Harness

One harness for every project and every AI coding tool.

- **Main harness** (this folder): the package, the installer, the registry of projects and the
  global memory. One for all projects. It can sit next to the project folders or be the folder
  that contains them (see `INSTALL.md`, section C).
- **Project harness** (`<project>/harness/`): installed into each project. The project's
  `AGENTS.md` points every AI at it; nothing is installed per AI.

## Quick start

New here? Open [docs/install-guide.html](docs/install-guide.html) in a browser: pick what you have (an
existing project, a new folder, a folder of projects, or a Main Orchestrator to set up) and your terminal,
and copy each command.

From Git Bash, macOS or Linux:

    bash bin/install.sh ../MyProject --dry-run     # see the plan
    bash bin/install.sh ../MyProject --yes         # apply it
    bash bin/install.sh ../MyProject --profile saas-multitenant --dry-run   # with the multi-tenant SaaS guardrails
    bash bin/scan.sh ..                            # look at every project in a folder (read-only)
    bash bin/install-all.sh ..                     # plan for every project; add --yes to apply
    bash bin/install-main.sh ../../Other/Harness --dry-run   # a Main Orchestrator (a folder like this one) elsewhere
    bash bin/status.sh                             # all projects (also brain/INDEX.md)
    bash bin/status.sh --json                      # the same, for a dashboard or app
    bash bin/skills.sh                             # every skill, global and per project
    bash bin/catalog.sh [add "..."]                # requirements every new app should consider
    bash bin/scorecard.sh                          # is each project getting better?
    bash bin/curate.sh [plan | apply --yes]        # tidy the global lessons (you approve)
    bash bin/sync.sh                               # share lessons between projects
    bash bin/sync-all.sh                           # sync, and upgrade every idle project: the plan; --yes applies
    bash bin/report.sh --yesterday                 # what was done

From Windows PowerShell or cmd:

    .\hm.cmd install C:\Apps\MyProject --dry-run
    .\hm.cmd status

New empty folder: add `--git-init`. Full procedure: `INSTALL.md`. Or open the AI here and type
`/harness`: a menu where you only pick choices. A picture of it all: `docs/harness-diagram.html`.

**A standalone Main Orchestrator.** `install-main <folder>` sets up, or upgrades, another folder like
this one: the scripts, the package and the menu, with an empty `brain/`. This folder's projects and
lessons are never copied, and an upgrade never touches the target's `brain/`. Give it a folder of its
own next to the projects (`C:\Apps\Harness`). A folder that directly contains projects is refused, with
`<folder>/Harness` recommended, unless you pass `--allow-projects` (`INSTALL.md`, section Y).

## How it works

Every session, in any AI, follows the same loop from the project's `AGENTS.md`:

1. **Boot** — `harness/init.sh` checks the project and prints a briefing: git state, current
   work, next feature, recent lessons (project and global).
2. **Checkpoint** — `feature.sh start` records the git commit the work starts from.
3. **Execute and review** — implementer writes and keeps the docs current, reviewer checks;
   `feature.sh check` counts failing runs and hands a stuck feature to the user. While building it can
   run a fast subset (`QUICK_TEST_COMMAND`); `done` always runs the full tests. Before any reviewer
   starts, the **pre-review gate** (`feature.sh ready`, `PRE_REVIEW`) runs lint, type checks and the
   approved checks, which costs no AI tokens, and the review is refused until it passed. Specialist
   reviewers join when the changed files call for them (database, tests), and a sanity checker
   looks at the whole before a release. In team mode (`PARALLEL` above 1; new projects start with
   5) the leader works in batches: read-only scouts, a plan `batch.sh check` accepts, several
   builders at once in their own git worktrees, the cheapest model that fits each task (one step
   stronger after a failed round). A high-risk task is reviewed on its own, with a security review.
   In a new project the low- and medium-risk tasks get one **final check** per pull request: their
   work waits on an integration branch, one reviewer marks every acceptance criterion SHIPPED,
   MISSING or DIFFERENT with evidence, a finding is fixed and re-checked on its own, and your branch
   moves only when every criterion shipped (or you accepted the difference) and the tests pass once.
   One documentation pass runs before the pull request. An upgraded project keeps a review per task
   and a pass per batch until it adds the settings (`INSTALL.md`, section E). Commands that share a test
   database or a port queue through `feature.sh serial`; a resource with **lanes**
   (`SERIAL_RESOURCES="e2e-lane:3"`) lets that many run at once, each told its lane in `HX_LANE`. Team mode commits on its own
   `harness/<id>` branches and moves your branch forward on `done`; with `PARALLEL=1` the harness
   never commits.
4. **Persist** — `feature.sh done` refuses unless tests pass, the review approves and the docs
   are recorded; it adds the feature to `docs/requirements.md`. `learn.sh` records lessons,
   `catalog.sh` records requirements every new app should consider. If it goes wrong, `feature.sh rollback` returns to the checkpoint.
   A lesson after a REJECT or a finding names its root cause; the next builder of the same files is
   shown it, and a cause that comes twice leads to a proposed automatic check that only you approve.
   `score.sh --batches` compares batches by review mode: time, review and fix rounds, escaped
   defects, and tokens where the AI tool shows them. `score.sh --time` shows where the time went: test
   runs, checks, waits for a lane or a test slot, and the gap before each review.

**On Windows** the project's harness scripts move themselves to WSL when it is installed and usable,
because programs start much faster there. The project's own commands (tests, lint, builds) still run in
Git Bash with the Windows tools, and git stays the Windows git. Without WSL everything runs in Git Bash;
`RUN_IN_WSL="no"` in `harness/config.sh`, or `HX_WSL=0` for one command, keeps it there. The main
harness's own commands always run in Git Bash.

A **profile** (`package/profiles/<name>/`) adds guardrails for one kind of product. The one shipped,
`saas-multitenant`, adds a security reviewer (a report of its own for each high-risk feature, one
combined report for the other tasks of a batch), a checklist document and a list of high-risk paths
(`INSTALL.md`, section X).

## Memory and learning

| What | Where | Written by |
|---|---|---|
| Work in progress, next step | `harness/progress/current.md` | `feature.sh`, the AI |
| Finished and rolled-back work | `harness/progress/history.md` | `feature.sh` |
| Events | `harness/progress/events.log` | every script and hook |
| Project lessons | `harness/memory/lessons.md` | `learn.sh` |
| Decisions | `harness/memory/decisions.md` | the AI or a person |
| Global lessons (the brain) | `brain/lessons.md` | `sync.sh`, `bin/learn.sh` |
| Copy of the brain in each project | `harness/memory/global.md` | `sync.sh` |
| Questions to the user and answers | `harness/progress/question_<id>.md`, `memory/decisions.md` | `feature.sh ask / answer` |
| Global checks | `package/harness/global-checks.tsv`, copied to `harness/global-checks.tsv` | `sync.sh` (after `learn.sh check approve --global`), an upgrade |
| Requirement catalog | `brain/catalog.md`, copied to `harness/memory/catalog-global.md` | `catalog.sh`, `sync.sh` |
| Living documentation | `harness/docs/` (architecture, infrastructure, design, domain, specs, requirements) | the AI, checked by `feature.sh docs` and `doctor.sh` |

The brain is deterministic: scripts, not an AI's judgement, decide what is remembered and shown.
A lesson becomes global when it is recorded with `--global`, or when the same lesson is recorded
in two or more projects. `init.sh` prints the same briefing in the same order every session.

## What is enforced

| Rule | Every AI | With hooks (Claude Code, Codex) |
|---|---|---|
| Feature not done unless tests pass, review approves and docs are recorded | yes (`feature.sh`) | yes |
| Stuck feature (attempt limit, same failure 3 times) waits on the user | yes (`feature.sh`) | yes |
| Feature order (`--after`), one at a time, lesson after failure | yes (`feature.sh`) | yes |
| A change to files a specialist covers (database, tests) is not done until that role passed or was waived with a reason | yes (`feature.sh`) | yes |
| Team mode: no two tasks of a batch with overlapping files, risky work only beside low-risk work, one command at a time on a serial resource, no change outside a task's fence, no task merged without an APPROVE and the required PASS reports, a documentation pass before the final close (`close --pr`, or each batch) | yes (`batch.sh`, `feature.sh`) | yes |
| Final check (new projects): your branch moves only at `batch.sh close --pr`, when every criterion is SHIPPED with evidence or accepted by you, no finding is open, and the tests and approved checks pass once on the integration branch | yes (`batch.sh`) | yes |
| A check you approved, for one project or for all (`global-checks.tsv`), runs at `done` and `close --pr`; no feature can change the list | yes (`feature.sh`, `batch.sh`) | yes |
| No install or uninstall while a session is active (1.2.0 projects) | yes (`install.sh`) | yes |
| No work on a broken project | reported by `init.sh` | reported by `init.sh` |
| Cannot end a turn while a feature is in progress and tests fail | asked | blocked |
| Cannot read real `.env` files, no recursive deletes | asked | blocked |

Hooks are a guardrail against mistakes, not a security boundary.

## Status

Version 1.7.0 (`score.sh --time`, the pre-review gate, `QUICK_TEST_COMMAND`, lanes for serial resources, the WSL route on Windows, and `install-main`; an upgraded project keeps its settings, so the gate is off there until it sets `PRE_REVIEW="yes"`). 1.6.0 (no combined final check when every task on the integration branch was reviewed on its own, no second test run at `close --pr` on the commit `done` already tested, and implementers run every check their change can break before hand-off). 1.5.0 (team mode is on in new projects, with up to 5 features at once; serial resources with a queue; low-risk work may run beside one high-risk task; cheaper starting models; three specialist roles, `db-reviewer`, `test-reviewer` and `sanity-checker`; the `saas-multitenant` profile; combined reviews for low- and medium-risk tasks and one documentation pass per pull request; one final check per pull request on an integration branch, fix-only re-reviews, lessons with root causes and proposed automatic checks, and `score.sh --batches`. Upgraded projects keep their settings. 1.4.0 added team mode: scouts, checked batches, models chosen by risk with step-ups, test slots, parking, a documentation pass per batch; 1.3.0 added parallel features: several in progress at once, each in its own git worktree; 1.2.5 added `skills.sh` to settle overlapping or contradicting skills; 1.2.4 added the arbiter and the escalation ladder for disagreements between agents, and a model per agent; 1.2.3 added the done gate for added agents, the state lock and the leader's arbitration rules; 1.2.2 added automatic upgrades of untouched files, `role.sh add` and skill conflict checks). The scripts and hooks were tested on Windows 11 (Git Bash, PowerShell, cmd) and Linux (WSL) with
fixture projects; section 6 of `docs/LEAN-DESIGN.md` says what was tested for each version. Not yet tested: macOS, and the hooks running inside Claude Code and
Codex themselves (they were tested with sample payloads). See `docs/LEAN-DESIGN.md`.
