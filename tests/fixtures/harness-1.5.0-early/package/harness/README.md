# Harness

A small set of files that guides and checks AI coding agents in this project. Any AI that reads
`AGENTS.md` uses it; nothing is installed per AI.

## Pieces

| Piece | What it is for |
|---|---|
| `../AGENTS.md` (harness block) | Entry point: the protocol every AI follows |
| `../CLAUDE.md` | One line, `@AGENTS.md`, so Claude Code loads the same file |
| `config.sh` | The one place for project settings (test command, gates, limits) |
| `init.sh` / `init.cmd` | Health check and session briefing |
| `features.json` | Features, status and order (`after`); changed only by `bin/feature.sh` |
| `progress/current.md` | The work in progress now |
| `progress/history.md` | One line per finished or rolled-back feature |
| `progress/question_<id>.md` | Present while a feature waits on the user; committed; `feature.sh answer` closes it |
| `progress/events.log` | Log written by the scripts (not committed) |
| `progress/scores.tsv` | Scored events (start, attempt, ask, answer, docs, review, refused, escalate, done, rollback, lesson; team mode: risk, stepup, resume, park, batch_check, batch_close); committed; read by `bin/score.sh` |
| `progress/.lesson_due` | Present while a lesson is owed after a rollback or REJECT; committed; cleared by `bin/learn.sh` |
| `progress/.active` | Time of the last harness action; not committed; install and uninstall refuse while it is recent |
| `progress/scout_<id>.md` | Team mode: a scout's report on a ready feature (risk, size, Touches, Docs, Shared, Questions) |
| `progress/batch.md` | Team mode: the batch plan (`batch.sh plan`), one section per task with its Risk, Fence, Shared and Brief, then "Later" |
| `progress/.batch` | Team mode: the checked batch (id, plan checksum, base commit); written by `batch.sh check`, removed by `close` |
| `progress/.serial.<resource>.1` | Present while a `feature.sh serial` command holds that resource; not committed |
| `progress/parked_<id>` | Team mode: present while a feature with its own worktree is set aside (it waits on the user); `feature.sh start` resumes it |
| `progress/documenter_<batch>.md` | Team mode: the documentation pass report, ending `Verdict: PASS` or `Verdict: FINDINGS (n)` |
| `progress/archive/` | Closed batch plans and their documentation reports |
| `memory/lessons.md` | Lessons learned here; written by `bin/learn.sh` |
| `memory/retired.md` | Lessons removed by `bin/curate.sh`, kept with the reason |
| `memory/global.md` | Lessons from all projects; copied in by the main harness |
| `memory/catalog.md` | Requirements found here that every new app should consider; `bin/catalog.sh add` |
| `memory/catalog-global.md` | The catalog from all projects; copied in by the main harness |
| `memory/decisions.md` | Decisions, the user's answers, and catalog adopt/skip choices |
| `docs/` | Index, architecture, infrastructure, design, domain, conventions, verification, escalation, requirements, specs/; a profile may add its own (`saas-multitenant.md`) |
| `roles/` | The sub-agents: leader, implementer, reviewer, arbiter, for team mode scout and documenter, and three specialists (`db-reviewer` and `test-reviewer`, called for by the changed files; `sanity-checker`, for a release check), each with a `name:` and `description:` and a card (purpose, inputs, outputs, may, may not, done when); `roles/index.md` lists them; `_template.md` starts a new one; ask the AI "Add a <job> agent ..." and it follows `skills/add-role/SKILL.md` |
| `.seeded` | Checksums of the role, skill and doc files as the harness wrote them; an upgrade refreshes a file only while it still matches. Commit it. |
| `hooks/` | Optional: stop-until-green and secrets guard for Claude Code and Codex |

## Commands

From Git Bash, macOS or Linux:

    bash harness/init.sh                       health check + briefing
    bash harness/bin/status.sh [--json]        state, for people or a dashboard
    bash harness/bin/feature.sh list|next
    bash harness/bin/feature.sh add "title" "criterion 1" "criterion 2" [--after F001]
    bash harness/bin/feature.sh start F001
    bash harness/bin/feature.sh where F001  /  sync F001   (PARALLEL > 1: the feature's worktree)
    bash harness/bin/feature.sh check F001     run tests; failures count as attempts
    bash harness/bin/feature.sh test F001      run tests in the feature's folder; never an attempt
    bash harness/bin/feature.sh serial F001 e2e-lane -- <command>   run it in the feature's folder, one at a time per resource (SERIAL_RESOURCES)
    bash harness/bin/feature.sh ask F001 [kind] "question"  /  answer F001 "answer"   (DECIDE=advisor: a kind)
    bash harness/bin/feature.sh docs F001 updated "architecture design" | none "why" | batch "architecture"
    bash harness/bin/feature.sh model F001 implementer|reviewer|scout|<role>   model and effort for a helper
    bash harness/bin/feature.sh risk F001 low|medium|high "why"  /  stepup F001 "why"  /  park F001 "why"
    bash harness/bin/batch.sh [scouts | plan | check | close]   team mode (PARALLEL > 1): the batch cycle
    bash harness/bin/feature.sh roles F001 [db-reviewer ...] | none "why"   (no names: show, with the roles the changed files call for)
    bash harness/bin/feature.sh arbitrate F001 technical|security|... "question"  /  ruling F001
    bash harness/bin/feature.sh review F001 APPROVE|REJECT "reasons" [harness|loop|graph]
    bash harness/bin/feature.sh done F001 "summary"
    bash harness/bin/feature.sh rollback F001 "reason" [harness|loop|graph]
    bash harness/bin/learn.sh [--global] [--tag TAG] "lesson"
    bash harness/bin/catalog.sh [add "..." | pending | decide R0001 adopt|skip "why"]
    bash harness/bin/recall.sh [word ...]
    bash harness/bin/doctor.sh                 docs (links, unlisted, unfilled, stale), roles, skills, sub-agents
    bash harness/bin/role.sh [add <name> "<description>" "<trigger>" [--skill S] [--writes-code] [--no-subagent] [--always] [--model M]]
    bash harness/bin/role.sh subagent <role>|--all   (Claude Code sub-agent files, with each role's model)
    bash harness/bin/skills.sh [plan | apply --yes]   overlapping or contradicting skills (propose, approve, apply)
    bash harness/bin/curate.sh [plan | apply --yes]   tidy the lessons (you approve)
    bash harness/bin/score.sh [--months N]           progress per month, failures by layer

From Windows PowerShell or cmd (do not type `bash` there; it may be the WSL launcher):

    harness\init.cmd
    harness\hx.cmd feature next
    harness\hx.cmd status --json

## To adapt it to this project

1. Set `TEST_COMMAND` in `harness/config.sh`. A new project starts in team mode (`PARALLEL=5`, the
   harness commits on its own branches); `PARALLEL=1` there means one feature at a time and no commits.
2. Let the AI do the Kickoff (see AGENTS.md): it fills architecture (with the folder layout),
   infrastructure, design, domain and conventions, and goes through the requirement catalog.
3. Add features with `feature.sh add`.

## What is enforced and what is asked

Enforced by scripts in every AI:
- `done` refuses unless the tests pass, the reviewer recorded APPROVE, a docs record exists
  (each document it names changed since the feature started: checksums taken at `start`), every
  required added role has a fresh report ending `Verdict: PASS`, no lesson is due and no question
  is open. A roles record is needed as soon as the project has an added role of its own, and when
  the changed files match the `paths:` of a role (`db-reviewer`, `test-reviewer`): name that role,
  or record `roles <id> none "why"` (it covers the roles matched at that moment, not later ones).
- One writer at a time: `feature.sh`, `learn.sh` and `catalog.sh` take a lock on the state.
- Disagreements: `arbitrate` sends technical ones to the arbiter, every other kind to the user;
  `ruling` records a ruling only with evidence; `done` refuses while a dispute is open.
- Failing test runs through `feature.sh check` or `done` are counted: `MAX_ATTEMPTS`, or the same
  failure three times in a row, turn the feature into a question for the user, and it cannot be
  checked or finished until an answer is recorded. Tests the AI runs directly are not counted,
  and the answer is recorded by whoever runs `feature.sh answer` (the AI, by protocol, only
  after the user replied).
- `start` refuses while a lesson is due, while another feature is in progress, before the
  features it comes `after` are done, or while it waits on the user.
- `init.sh` refuses to report READY on a broken project.
- Team mode (`PARALLEL` above 1): `batch.sh check` refuses a plan whose tasks could collide
  (overlapping fences or `SHARED_FILES` paths, a shared name that is not in `SERIAL_RESOURCES`, a
  dependency inside the batch, a missing scout report or brief, a high-risk task beside one that
  is not low risk, more than `PARALLEL` tasks); `start` needs a checked,
  unchanged plan that lists the feature (or, with no batch open, runs one feature alone); `done`
  refuses a change outside the task's fence; test runs wait for one of `TESTS_AT_ONCE` slots;
  `feature.sh serial` runs one command at a time per resource across all features;
  `close` refuses until the documenter's PASS report is newer than the last task finished, and
  commits only documentation (`DOC_PATHS`). Which model a helper runs on is a rule for the
  leader (`feature.sh model` prints it); the scripts cannot check it.

Enforced only where hooks are installed and approved (Claude Code, Codex): ending a turn while a
feature is in progress and tests fail (allowed while it waits on the user); reading real `.env`
files; recursive deletions.

Warned, not enforced: OVER BUDGET, another session active, docs to fill, Kickoff needed.
Everything else in `AGENTS.md` is an instruction the AI is asked to follow.

## Data for a dashboard

Read files and commands; never parse chat. `status.sh --json` returns:
`project, path, harness_version, test_command, known_red, counts{pending, in_progress, done, waiting},
current{id, title, attempts, max_attempts, hours} | null,
in_progress[{id, title, attempts, hours, worktree}], parallel,
team{on, agents_at_once, tests_at_once, decide, min_parallel_fanout, serial_resources[], batch{id, checked, tasks[]} | null, parked[]},
next{id, title} | null,
waiting[{id, question, asked}], lesson_due, upgrade_available (newer package version or null), kickoff_needed, active_minutes_ago, lessons,
global_lessons, catalog, features[{id, status, title, after[], waiting}]`.
`progress/scores.tsv` is `date <TAB> event <TAB> id <TAB> detail`; `progress/events.log` is
`UTC time <TAB> event <TAB> detail`.

## Requirements

Git. On Windows, Git for Windows (it provides the bash these scripts use). Nothing else.
