# Installation procedure

For an AI or a person. Commands are shown as `bash bin/<name>.sh`; from Windows PowerShell or cmd
use `.\hm.cmd <name>` with the same arguments (for example `.\hm.cmd install C:\Apps\MyApp --dry-run`).

Requirement: Git. On Windows, Git for Windows (it provides the bash the scripts use). Nothing else.

## What an install writes

Only these, inside the one project named:

- `harness/` — the harness folder.
- `AGENTS.md` — one marked block appended at the end (the file is created if missing).
  Nothing else in an existing file changes.
- `CLAUDE.md` — one marked block at the top containing `@AGENTS.md` (created if missing;
  skipped if the file already imports `AGENTS.md`).
- With `--hooks`: `.claude/settings.json` and/or `.codex/hooks.json`, only if that file does
  not exist yet. An existing settings file is never modified.

- With `--profile <name>`: the profile's files inside `harness/`, and in `harness/config.sh` the
  setting `PROFILE`, and `HIGH_RISK` when it is empty (section X).

The installer never writes outside the project, never changes the project's own code or settings, refreshes a seeded role, skill or doc file only while it is untouched (section E), and never commits.

**A new project starts in team mode** (`PARALLEL=5` in `harness/config.sh`, section W): several
features are built at once, and from then on the harness's scripts commit on `harness/<id>` branches
and move your branch forward when a feature is done. Set `PARALLEL=1` for one feature at a time and no
commits. It also starts with combined reviews for low- and medium-risk work and one documentation pass
per pull request (section W, "Lean reviews"). An upgraded project keeps what it had (section E).

## Stop and ask the user when

- The project was not named by the user.
- The installer refuses (it prints why): uncommitted changes, a `harness/` folder that is not
  ours, a folder inside a larger git repository, an empty folder without `--git-init`.
  Do not pass `--allow-dirty` or `--allow-nested` without the user's say-so.
- An AI session used the harness in that project in the last `ACTIVE_MINUTES` (30) minutes:
  install, upgrade and uninstall refuse. Ask the user to stop that session; pass
  `--force-active` only if they confirm no session is running (section N).
- The plan shows a warning about `AGENTS.override.md` or about `CLAUDE.md`/`AGENTS.md` files
  above the project.
- The health check after install does not print `READY`.

## A. Existing project

1. Preview: `bash bin/install.sh <project> --dry-run`
2. Show the user the plan and any warnings. Confirm the detected `TEST_COMMAND` with them; if it
   is wrong or missing, add `--test-cmd "<command>"`. If the product is a multi-tenant SaaS, offer
   `--profile saas-multitenant` (section X).
3. Apply: `bash bin/install.sh <project> --yes` (plus `--test-cmd` if needed).
4. Read the health check it prints.
   - `READY`: go to step 5.
   - Tests already failing before the install: tell the user. Only if they accept working on a
     red project for now: `bash bin/install.sh <project> --known-red --allow-dirty --yes`.
5. Check: `git -C <project> status --short` lists only `harness/`, `AGENTS.md`, `CLAUDE.md`
   (and hook files if requested).
6. Tell the user to review and commit. Do not commit unless asked.

## B. Empty folder (new project)

1. Preview: `bash bin/install.sh <folder> --git-init --dry-run`
2. Apply: `bash bin/install.sh <folder> --git-init --yes`
   (`git init` is needed: without a git root Codex reads `AGENTS.md` only in the folder it is
   started in and runs read-only.)
3. The health check prints `READY` with "no test command set yet" and **KICKOFF NEEDED**.
4. Open the AI in the folder and describe what you want to build. The Kickoff (in the AGENTS
   block) makes it, before any code:
   - agree the stack and the folder layout with you;
   - write them in `harness/docs/architecture.md` (its Folder layout table says where each kind
     of file goes), `infrastructure.md`, `design.md`, `domain.md` (business rules, from you
     only), `conventions.md`, `memory/decisions.md` and `TEST_COMMAND`;
   - go through the requirement catalog with you (`catalog.sh pending`: what other projects
     found every app needs) and record adopt or skip for each (section O);
   - ask whether the product is a multi-tenant SaaS: if so, go through
     `harness/docs/saas-multitenant.md` with you, or tell you how to add it (section X);
   - add the first features with `feature.sh add` (`--after` for order), then create the folders.
   This is how later sessions know where new code goes and how the parts fit.
5. If you want to use a scaffolder (`npm create ...`, `dotnet new ...`), either run it before the
   install and commit, or let the AI run it during the Kickoff. Some scaffolders refuse a folder
   that is not empty (UNVERIFIED per tool); the AGENTS block tells the AI to use a subfolder and
   move the files up, or ask you.
   Features cannot be marked done until `TEST_COMMAND` is set.

## C. A folder that holds several projects

There is one main harness for all of them, and one independent `harness/` inside each project.

1. Choose where the main harness lives. Both work, and the registry stores projects by relative
   path either way, so the whole tree stays movable.
   - **Sibling** (recommended): the main harness is a folder next to the projects, for example
     `C:\Apps\Harness` beside `C:\Apps\ProjectA`. Its instructions stay out of project sessions.
     To make one: `bash bin/install-main.sh C:/Apps/Harness --dry-run`, then `--yes` (section Y).
   - **Parent**: the main harness is the folder that contains the projects:
     `bash bin/install-main.sh <folder> --allow-projects`. Start the AI there to act as the
     orchestrator. Trade-off: Claude Code also loads that `AGENTS.md` into every project session
     below it, including projects that do not use the harness. That is why `install-main` refuses
     such a folder without `--allow-projects`.
2. **Scan the folder** (read-only): `bash bin/scan.sh <folder>`. One line per sub-folder:
   whether it is a git project, whether it already has `AGENTS.md`/`CLAUDE.md`, the detected
   stack and test command, and what `install-all` would do with it (install, upgrade, current,
   skip, blocked).
3. **Plan for every project at once** (changes nothing): `bash bin/install-all.sh <folder>`.
   It prints each project's install plan, then a summary of what would be installed and what is
   left alone, with the reason.
4. **Apply** after the user agrees: `bash bin/install-all.sh <folder> --yes`, optionally with
   `--skip "A,B"` or `--only "A,B"` (and `--hooks claude,codex`).
   - Acts only on sub-folders that are git repositories at their own root with no uncommitted
     changes. Everything else is listed as left alone and not touched.
   - Each project gets its own independent `harness/`. Nothing is written in the folder itself.
   - Plain folders without git, and empty folders, are skipped: install those one at a time
     with procedure A or B if they are projects.
5. **Index.** `brain/INDEX.md` is regenerated: one row per project with path, stack, harness
   version, test command, feature counts and lessons. It is rewritten by every install,
   uninstall and sync; do not edit it.
6. `bash bin/status.sh` shows the same projects as a table in the terminal.
7. `bash bin/sync.sh` moves lessons: `--global` lessons and lessons recorded in two or more
   projects go up to `brain/lessons.md`; the brain's lessons and `brain/skills/` go down to
   every project. Run it after work sessions, or whenever the user asks. `bash bin/sync-all.sh` does
   this and also upgrades every idle project (section "Upgrade to 1.8.1").

## D. Hooks (optional; Claude Code and Codex only)

    bash bin/install.sh <project> --hooks claude,codex --allow-dirty --yes

Hooks add enforcement: the AI cannot end a turn while tests fail, cannot read real `.env` files,
and cannot run recursive deletions outside build folders. They do nothing until a person approves
them in the tool (Claude Code: trust the folder; Codex: trust the project, then `/hooks`).
After any upgrade that changes a hook script, Codex needs the approval again.

If the project already has `.claude/settings.json` or `.codex/hooks.json`, the installer leaves
it alone and says so. Merge the entries from `harness/hooks/claude.settings.json` or
`harness/hooks/codex.hooks.json` by hand, with the user.

## E. Upgrade

Run the install again: `bash bin/install.sh <project> --dry-run`, then `--yes` (or ask the AI in
the main harness: "Upgrade the harness in <project>"). What it does to each kind of file:

| File | On upgrade |
|---|---|
| Harness-owned: `harness/bin/`, `harness/hooks/`, `init.sh`, `init.cmd`, `hx.cmd`, `README.md`, `VERSION`, `.gitattributes`, `.gitignore`; the marked blocks in `AGENTS.md`/`CLAUDE.md` | Replaced (`update`) |
| Instructions and templates the harness seeded: `roles/*.md`, `skills/*`, `docs/*.md` | Replaced (`refresh`) **only if untouched** since the harness wrote them (checksum in `harness/.seeded`, line endings ignored). Changed by the project: kept, listed under "Kept:" with the path of the new version to compare |
| `roles/index.md`, `skills/index.md` | Never replaced; missing package rows are **merged** into the table (`merge`), the project's rows stay |
| State and settings: `config.sh`, `features.json`, `progress/`, `memory/` | Never touched (except the two read-only brain copies `memory/global.md` and `memory/catalog-global.md`, and the settings you pass yourself: `--test-cmd`, `--known-red`, `--profile`) |
| Files of the profile named by `PROFILE` in `config.sh` (section X) | Like the seeded files: created, refreshed only if untouched; their rows are merged into `roles/index.md` and `docs/index.md` |
| New package files | Created |

If nothing is out of date it says "Nothing to change"; a second run after an upgrade always says so.

- **You are told when to upgrade.** Each project's briefing shows `UPGRADE AVAILABLE` when the
  main harness has a newer package (`harness/.main` holds the main harness path; git-ignored).
  Main `status` marks outdated projects with `*`; `status --json` has `upgrade_available` (the newer package version, or null) per project.
- Uncommitted changes inside `harness/` (lessons, progress, a synced `global.md`) do not block an
  upgrade; changes anywhere else in the project do.
- A feature in progress stays in progress.
- Projects installed before 1.2.2 have no `harness/.seeded` yet, so on their first upgrade to
  1.2.2 any seeded file that differs is kept (listed under "Kept:"); from then on untouched files
  are refreshed automatically. For old role files, ask the AI in the project: "Refresh the role
  files from the harness package, keeping our own steps".
- Many projects at once: `bash bin/install-all.sh <folder>`, then `--yes` (section C).

### Upgrade to 1.9.0 — what changes for a project

- **Nothing to set.** The upgrade adds no line to `config.sh` and changes no gate.
- **Reuse before writing.** A scout report has a new list, `Reuse:`: the helpers, modules and components the feature
  can call or parameterize. `batch.sh plan` copies it into the task's section. A feature built on its own gets the
  same list in its plan. Older scout reports and pre-scoped specs without it work as before.
- **Shared pieces and dead code.** The implementer follows the Rule of 2-3: one use stays plain, a repeated pattern
  becomes one shared piece with parameters, and shared code gets no `if/else` for a single case. It removes what the
  change left unused, or lists it under `Cleanup:` in `impl_<id>.md`. The reviewer checks this. A refactor of a shared
  file that running tasks would collide on waits for one cleanup feature at the end of the batch, which you approve.
- **Optional hygiene report** (no AI tokens). To use it, install the tools in the project and add for example:

      HYGIENE_CMD="npx --no -- knip --reporter compact; npx --no -- jscpd src"   # unused code; copied code

  `feature.sh ready` puts the end of its output in `diffsum_<id>.md`, and `batch.sh final` prints it for the whole pull
  request. Whatever it finds, it refuses nothing: such tools also list what was there before. To make a check
  mandatory, put it in `PRE_REVIEW_COMMAND`. The command must only print: one that changes files is refused.
- **Role files you changed yourself are kept,** as in every upgrade (listed under "Kept:"). Such a project gets these
  rules only when you add them there: ask its AI "Refresh the role files from the harness package, keeping our own steps".

### Upgrade to 1.8.2 — what changes for a project

- **Nothing to set.** No new line in `config.sh`, no changed gate, no automatic commits.
- **State files survive a crash.** `features.json`, the current-work notes, the start, batch and integration records
  and `timing.tsv` are written to a temporary file, flushed, then renamed into place.
- **An empty or cut-off `harness/features.json` is refused,** with the git command that restores it. Before, it read
  as "no features" and the next `feature.sh add` started again at F001.
- **The session start shows a RECOVERY section** when work was interrupted: git's left-over `index.lock` files (exact
  path; never deleted for you) and each feature in progress with uncommitted files, with its resume command.
- **`bash harness/bin/doctor.sh --recover`** after a crash or a power cut: checks `features.json`, clears the locks and
  temporary files of commands that are gone, and prints how to resume each feature in progress.
- `progress/.active` now also holds a pid. A main harness older than 1.8.2 that reads such a project calls it busy:
  upgrade every main harness you use first.

### Upgrade to 1.8.1 — what changes for a project

- **Your settings stay as they are.** The upgrade adds no line to `config.sh`. Without the lines below a
  project keeps the 1.8.0 rungs; a new project has them. To use them, add:

      START_RUNGS="low=1 medium=2 high=4"   # where builders start on MODEL_LADDER, by position
      LOW_STEPUP_AFTER=2                    # a low-risk task moves up one rung after 2 failed runs

  Low-risk tasks (copy, styles, simple UI wiring) then start on the cheapest rung and step up by themselves
  (also with `DECIDE="user"`); medium and high start where they did, and the checkers stay one rung above
  medium. The rungs are read by position, so a ladder whose model names are not haiku or sonnet starts
  high-risk work on the right rung too (the 1.8.0 name rule put it on rung 1).
- **No scout for a pre-scoped feature.** A `harness/docs/specs/<id>.md` with the scout's `Touches:` and
  `Questions:` lines (and `Risk:`; without it: medium) is read in place of a scout report.
  `batch.sh plan --no-scout` also lets in obvious features with neither; the leader writes their fences and
  `batch.sh check` refuses any that collide.
- **Scoped UI and e2e checks.** The implementer and the reviewers run only the specs of the routes and
  components a feature changed; the full suite runs once per batch (after `feature.sh sync` before the last
  task, and at `batch.sh final` / `close --pr`). The role files come with the upgrade.
- **Tips, not warnings.** `doctor.sh` (and the session start in team mode) prints a `TIP` line when
  `PRE_REVIEW_COMMAND`, `QUICK_TEST_COMMAND` or, with a lockfile, `WORKTREE_SETUP` is empty. A tip never
  counts as a warning.

### Upgrade to 1.8.0 — what changes for a project

- **Global checks.** `harness/global-checks.tsv` (from the main harness, replaced by every upgrade) runs next
  to the project's own `harness/checks.tsv`: at `feature.sh ready`, `done`, `batch.sh docs`, `final` and
  `close --pr`, without AI tokens. For one cause the project's own line runs, so you can replace a global
  check that does not fit: `learn.sh check approve <cause> "<command>"`. Neither file may change through a
  feature or a fix; a session start says so when the global file is not the main harness's copy.
- **Where a check belongs.** `learn.sh check propose --scope global|project|workflow` (default `project`);
  you answer Global (`check approve --global <cause>`), Project (`check approve <cause>`) or Dismiss
  (`check dismiss <cause> "what was fixed"`; it comes back if the cause does). `batch.sh close` prints the
  waiting ones and the AI asks you. `--global` runs at once in that project; `sync-all` takes it to the others.
- **`close --pr` refuses while unfinished work started from the integration branch,** a parked feature
  included: deleting the branch made that work impossible to merge. Finish it, or roll it back (its work stays
  on a branch of its own). `batch.sh cleanup` removes a merged branch whose folder was in use at the close.
- Proposals, approved checks and start records from 1.7.0 keep working.

**All idle projects at once (from the main harness).** `bash bin/sync-all.sh` shows the plan, `--yes` applies it
(`--only "A,B"`, `--skip "C"`; `upgrade-all` is the same command): it runs `sync`, adds the checks you approved for every project to
`package/harness/global-checks.tsv`, and upgrades each registered project that is idle. A project with an AI
session in the last minutes, an open batch or integration branch, a feature in progress or parked, or
uncommitted changes outside `harness/` is listed with the reason and not written. Nothing is committed: it prints
the commit command of each project (team mode starts no feature there before that commit).
Only approvals committed in the project count. A cause or command that holds an absolute path or a project's name is not promoted, because `install-main` copies
`package/` to other main harnesses. To retire a global check, delete its line there and run `sync-all`:
`brain/promoted-checks.tsv` remembers it, so only a newer approval adds it again. `install-main` keeps the
target's own global checks and adds only new ones.

### Upgrade to 1.7.0 — what changes for a project

- **Your settings stay as they are.** The upgrade adds no line to `config.sh`; a missing `PRE_REVIEW`
  line means `"no"`, so the review gate is off until you add the lines below (a new project has them).
- **Where the time goes:** every test run, quick run, approved-check run, pre-review run and
  `feature.sh serial` run is timed in `harness/progress/timing.tsv` (its wait for a test slot or a lane
  kept apart), and so is the gap from the implementer's report to the review verdict.
  `bash harness/bin/score.sh --time` shows the table; the main harness `scorecard` adds one line per project.
- **The mechanical checks before any reviewer** (no AI tokens): add

      PRE_REVIEW="yes"
      PRE_REVIEW_COMMAND="pnpm lint && pnpm typecheck"   # your project's own static checks

  Then `bash harness/bin/feature.sh ready <id>` runs them and the approved checks (`harness/checks.tsv`),
  checks that `impl_<id>.md` has a `Checks run:` list (one that names a UI, layout or end-to-end check
  when screens or styles changed), and writes `harness/progress/diffsum_<id>.md`, which reviewers read
  first. `feature.sh review` refuses until `ready` passed on the same files with the same commands;
  `batch.sh final` runs the same checks on the integration branch before the reviewer's brief.
  `done` still runs the full tests and the approved checks itself.
- **Quick tests while building:** `QUICK_TEST_COMMAND="..."` (optional) is what `feature.sh check` runs,
  with `$HX_CHANGED` (the changed files) and `$HX_CHANGED_FILE` (one per line). When nothing changed
  yet, or a dependency, build, test-settings or database file changed, it runs the full `TEST_COMMAND`.
  `done` and `close --pr` always run the full `TEST_COMMAND`.
- **Lanes:** `SERIAL_RESOURCES="e2e-lane:3"` lets three runs use that resource at once; each run gets
  `HX_LANE` (1 to 3), so give each lane its own port or database first. A bare name is one lane.
- **Windows: the harness scripts run in WSL when they can.** Git Bash starts every program slowly on some
  PCs (an antivirus scans each start); WSL starts them in under a millisecond. When WSL is installed, the
  first harness command checks once that WSL reaches the folder, Windows git (`git.exe`) and Git Bash, and
  writes the answer to `harness/progress/.wsl_ok` (not saved in git; delete it to check again). From then
  on every harness script and hook moves itself to WSL. Nothing about the project changes: its own commands
  (`TEST_COMMAND`, `QUICK_TEST_COMMAND`, `PRE_REVIEW_COMMAND`, `WORKTREE_SETUP`, approved checks and
  `feature.sh serial` commands) still run in Git Bash with the Windows toolchain (node, pnpm, git), with
  stdin from `/dev/null`; git is always the Windows `git.exe`, and paths in messages and JSON stay `C:/...`.
  A stop of a run (TERM, INT or HUP, or WSL going away) ends the command's process group, as Ctrl-C does in
  Git Bash. To keep everything in Git Bash: `RUN_IN_WSL="no"` in `config.sh`, or `HX_WSL=0` for one
  command. The main harness commands (`install`, `status`, `sync`) stay in Git Bash. On this PC the same
  seven steps (add, start, two checks, status, doctor, score) took 24 s in Git Bash and 6 s through WSL;
  `doctor` alone 12 s and 1 s.

### Upgrade to 1.6.0 — what changes for a project

- **No setting changes.** The upgrade adds no line to `config.sh` and every gate stays. It removes work
  that was done twice in the final check (`REVIEW_GRANULARITY="final_check"`):
  - When every task on the integration branch is high risk and was reviewed on its own (its own APPROVE,
    the `security-reviewer` and every required role PASS, recorded by `feature.sh done` in
    `progress/int_own`), no finding was ever recorded and nothing was committed there since (after
    a `batch.sh sync` or a fix the report is needed again), `batch.sh final` says no combined final check is
    needed and `batch.sh close --pr` needs no `final_check.md`. One low- or medium-risk task on the
    branch, or one whose risk was raised later, keeps the report mandatory.
  - `batch.sh close --pr` does not run `TEST_COMMAND` again when `.worktrees/_pr` is still exactly the
    commit `feature.sh done` tested with the same `TEST_COMMAND` (`progress/int_tested`). The approved
    checks (`harness/checks.tsv`) always run.
- **Implementers run every check the change can break before they hand back** (role step 4b): UI,
  layout and end-to-end tests of the screens it touches, the negative and waiting cases, accessibility
  and lint. `impl_<id>.md` lists them under `Checks run:`; the leader sends a missing one back before
  any reviewer starts. Refresh edited role files by asking the AI in the project, as above.

### Upgrade to 1.5.0 — what changes for a project

- **Your settings stay as they are.** The upgrade writes no new line in `config.sh`. A missing
  `PARALLEL` or `TESTS_AT_ONCE` line keeps meaning 1, so no project enters team mode by itself;
  only a new project starts with 5 and 3. Missing `SECURITY_REVIEW_MODE`, `REVIEW_GRANULARITY` and
  `DOC_PASS_MODE` lines keep the old behaviour too (next point). The other missing lines get the new defaults:
  `AGENTS_AT_ONCE=12`, `MIN_PARALLEL_FANOUT=5`, `SHARED_FILES=""`, `SERIAL_RESOURCES=""`,
  `SERIAL_WAIT=1800`, `PROFILE=""`. A line that is there always wins, so an old
  `AGENTS_AT_ONCE=5` stays 5: change it by hand to get more helpers.
- **Lean reviews are off until you turn them on.** A new project has them on. An upgraded project
  (from 1.4.0, or from an earlier 1.5.0) keeps a review and reports for every task and a documentation
  pass for every batch until its owner adds these three lines to `harness/config.sh`:

      SECURITY_REVIEW_MODE="high_risk_or_pr"
      REVIEW_GRANULARITY="risk_based"
      DOC_PASS_MODE="per_pr"

  Add them between two batches, check `HIGH_RISK` (below), then run in the project:

      bash harness/bin/doctor.sh

  (Windows PowerShell or cmd: `harness\hx.cmd doctor`.) Each line works without the others; section W,
  "Lean reviews", says what each one does. To go back, delete the line, or set `"every_task"`,
  `"per_task"` or `"per_batch"`.

  The version number is still 1.5.0, so a project that is already on 1.5.0 gets no UPGRADE AVAILABLE
  notice: run the install on it again to get these scripts before you add the lines.

  | Still enforced | Relaxed |
  |---|---|
  | `done` refuses a task without an APPROVE that names it, without a fresh `Verdict: PASS` from each required role, and without passing tests on the exact commit that is merged | One APPROVE may name several low- and medium-risk tasks: one reviewer reads them together |
  | A high-risk task has a review and reports of its own. If the project has a `security-reviewer`, it is required for that task, and `roles <id> none "why"` cannot waive it | **A low- or medium-risk task no longer gets a security pass of its own.** One security report and one test report cover all such tasks of a batch |
  | `db-reviewer`, every other added role, and features outside an open batch work as before | A task that changes only documents and styles needs no `security-reviewer` or `test-reviewer`, not even one with `required: always` |
  | The documentation pass must end in PASS before the final close | The documents may lag behind the code between batches. `doctor.sh` and `batch.sh` say that the pass is due; no script can stop you from opening a pull request without it |

  **So `HIGH_RISK` must list the project's sensitive paths** (sign-in, permissions, tenant separation,
  money, personal data, migrations). With an empty `HIGH_RISK` only the rating by the scout, the plan or
  `feature.sh risk` makes a task high risk, and a rating that is too low costs the task its own security
  pass. `doctor.sh` does not warn about an empty list. It does warn when `HIGH_RISK` is set and the
  project has no `security-reviewer` role, because high-risk tasks then get no security review of
  their own: add one (section K1) or install a profile that has one (section X).
- **The final check is off until you turn it on.** A new project has it. It replaces the combined code
  review of the low- and medium-risk tasks with one check per pull request (section W, "Final check").
  It needs team mode. The version number stays 1.5.0, so first run the install on the project again,
  also when it is already on 1.5.0 (no UPGRADE AVAILABLE notice tells you):

      bash bin/install.sh <project> --dry-run
      bash bin/install.sh <project> --yes

  Then, between two batches (no batch open in `batch.sh`), set this line in `harness/config.sh`
  (change it if it is there; add the other two lines of "Lean reviews" if they are missing), and run
  `bash harness/bin/doctor.sh`:

      REVIEW_GRANULARITY="final_check"

  `MAX_FIX_ROUNDS=2` (fix rounds per criterion before it waits on you) is the default without a line.
  To go back, set `"risk_based"` or `"per_task"` after a `batch.sh close --pr`, when no integration
  branch is open.

  | Still enforced | Relaxed |
  |---|---|
  | A high-risk task has its own review, and its own security review when the project has a `security-reviewer`. The final check does not repeat them | A low- or medium-risk task of the open batch is merged without a reviewer's APPROVE (into the integration branch only) |
  | `done` still needs passing tests on the merged commit, the approved checks, the docs record, the required role reports (the combined security and test reports included), no lesson due, and the fence | Its code review is the final check, at the end of the pull request, not before the merge |
  | Your branch takes no unchecked code: it moves only at `batch.sh close --pr`, when every criterion is SHIPPED with evidence or accepted by you, no finding is open, and the tests and approved checks pass once on the integration branch | `feature.sh review F001,F002 APPROVE` is refused (a REJECT for one task still works) |
  | Only you accept a MISSING or DIFFERENT criterion (`batch.sh accept`) and approve an automatic check (`learn.sh check approve`); the roles tell the AI never to run these unasked | A finding is re-checked on its own (`batch.sh refix`): the reviewer sees only the finding, the fix and the affected tests, and the full tests run once, at `close --pr` |

- **`SHARED` still works.** It is now two settings. Each entry of `SHARED` that has a `/` or a `.`, or
  that names an existing file or folder, counts as `SHARED_FILES` (two tasks of one batch may never both
  claim it). Every other entry (`test-db`, `e2e-lane`) counts as `SERIAL_RESOURCES`: the tasks may now be in one
  batch, and the commands that use the resource queue through
  `feature.sh serial <id> <resource> -- <command>`. Check that split once. To keep two such tasks apart as
  before, leave the name out of `SHARED` and `SERIAL_RESOURCES`: a name a scout reports that is in
  neither setting still blocks.
- **High risk:** a high-risk task may now run beside low-risk tasks whose files do not overlap. It never
  runs beside another high-risk or a medium-risk task. `HIGH_RISK` entries that start with a wildcard
  (`*/auth/*`, `*.sql`) now match only the paths they describe, in any letter case; `*/auth/*` does not
  reach an `auth/` folder at the project root, so list that too.
- **Models start lower:** scout and documenter on the first rung, the implementer of a low- or
  medium-risk task on the second, reviewers of a task that is not high risk at most on the fourth; a
  security or database reviewer never below the fourth (section W). Rerun
  `bash harness/bin/role.sh subagent --all` so the Claude Code sub-agent files follow.
- **Three new roles**, with their rows merged into `roles/index.md`:

  | Role | Required when |
  |---|---|
  | `db-reviewer` | The feature changed a file its `paths:` line covers (database files) |
  | `test-reviewer` | The feature changed a file its `paths:` line covers (test files) |
  | `sanity-checker` | You name it on a release check: `feature.sh add "Release check: <milestone>" --after F010,F011`, start it, then `feature.sh roles <id> sanity-checker` |

  This applies at once, also to a feature in progress and with `PARALLEL=1`: `done` refuses when the
  changed files match a role that is not on the record. Name it, or record
  `feature.sh roles <id> none "why"`. These roles alone do not make a roles record necessary for other
  features (section K4). Most features add or change tests, so expect `test-reviewer` on most of them.
  If the project already has a role with one of these names, its file is kept.
- **Profiles** (section X): `install <P> --profile saas-multitenant` adds the multi-tenant SaaS
  guardrails. Without it nothing of a profile is installed.
- New commands: `feature.sh serial`; `batch.sh review` and `batch.sh docs` (both only print);
  `batch.sh close --pr`; `feature.sh review F001,F002 APPROVE "reasons"`. `feature.sh roles <id>` also
  prints the roles the changed paths match. With the final check: `batch.sh final`, `fix`, `fixed`,
  `refix`, `sync` and `accept`; in every mode: `feature.sh usage`, `feature.sh add ... --fixes`,
  `learn.sh --cause` and `learn.sh check`, `score.sh --batches`.
- `status --json`: `team` also has `min_parallel_fanout`, `serial_resources`, `security_review_mode`,
  `review_granularity`, `doc_pass_mode`, `docs_due` (the batches whose documentation pass is due) and
  `final_check` (branch, open, criteria, shipped, open findings; null unless the final check is on).
  `doctor.sh` checks the new settings, and warns in team mode when `AGENTS_AT_ONCE` is not above
  `PARALLEL`, and when a documentation pass or a final check is due; it lists proposed and approved
  automatic checks.

### Upgrade to 1.4.0 — what changes for a project

- **Team mode** (section W), off by default: with `PARALLEL=1` the flow is the same as before.
  With `PARALLEL` above 1 the leader works in batches: read-only scouts, a plan that
  `batch.sh check` must accept, builders in their own worktrees, one documentation pass, then
  `batch.sh close`. A feature in progress during the upgrade finishes normally where it was
  started; batches wait until it is done.
- New settings, with defaults in `lib.sh` so an older `config.sh` keeps working (add a line to
  change one): `AGENTS_AT_ONCE`, `TESTS_AT_ONCE`, `TEST_WAIT`, `SHARED`, `HIGH_RISK`,
  `MODEL_LADDER`, `DECIDE`, `DOC_PATHS`. `doctor.sh` checks their values.
- Two new core roles, `scout` and `documenter` (their rows are merged into `roles/index.md`). In
  Claude Code register them: `bash harness/bin/role.sh subagent --all`. `role.sh add` refuses
  those names.
- New commands: `batch.sh [scouts | plan | check | close]`; `feature.sh model`, `test`, `risk`,
  `stepup`, `park`; `feature.sh docs <id> batch "..."`; `feature.sh ask <id> <kind> "..."` (a kind
  is required with `DECIDE=advisor`).
- With `PARALLEL` above 1, every test run through the harness takes one of `TESTS_AT_ONCE`
  slots; the stop hook does not wait for one.
- `status --json` has `team`; `score.sh` has STEPUPS and BATCHES columns.

### Upgrade to 1.3.0 — what changes for a project

- **Parallel features** (section W), off by default (`PARALLEL=1`): with 1 the flow is the same
  as before. Add `PARALLEL=2` and `WORKTREE_SETUP="..."` to `harness/config.sh` to turn it on.
  The harness's commits name `COMMIT_AS` (default `Harness AI <harness@localhost>`) as committer
  and you as author; add `COMMIT_AS="..."` to change it.
- Per-feature state: `progress/start_<id>`, `docbase_<id>.tsv` and (parallel) `current_<id>.md`.
  A feature in progress during the upgrade finishes normally (the old files are read).
- New commands `feature.sh where`, `feature.sh sync`; `status --json` has `in_progress` (a list)
  and `parallel`; `current` stays for older readers.

### Upgrade to 1.2.5 — what changes for a project

- `harness/bin/skills.sh` (show, `plan`, `apply --yes`) settles overlapping or contradicting
  skills (section T). `doctor.sh` warns about a `SKILL.proposed.md` left waiting.

### Upgrade to 1.2.4 — what changes for a project

- **Arbiter** role and the escalation ladder (section V): `feature.sh arbitrate` and `ruling`;
  `done` refuses while a dispute is open. The arbiter is a core role, so it does not switch on
  the roles gate.
- **Models per agent:** `role.sh add ... --model M`; `role.sh subagent <role>|--all` writes the
  Claude Code sub-agent files (run it once after the upgrade; `init.sh` reminds you).
- `done` now runs the tests before taking the state lock, so a long test run does not block
  other agents.
- `config.sh` is yours and is not changed: add the `ARBITER*` and `MAX_ARBITRATIONS` lines to
  change the defaults.

### Upgrade to 1.2.3 — what changes for a project

- **Roles gate:** in a project with added roles, `done` needs `feature.sh roles <id> ...` (or
  `none "why"`) and a fresh `Verdict: PASS` report from each required role (section K4). A
  feature already in progress is affected at once; record its roles before `done`.
  `REQUIRE_ROLES="no"` switches it off.
- **State lock** for `feature.sh`, `learn.sh` and `catalog.sh` writes (section U).
- `role.sh add --always`; the leader role has the roles step and the arbitration rules (an
  untouched `leader.md` is refreshed by the upgrade; an edited one is listed under "Kept:").

### Upgrade to 1.2.2 — what changes for a project

- Untouched roles, skills and doc templates are refreshed; index rows are merged (table above).
- `harness/bin/role.sh add` writes a new agent's fixed parts in one step (section K).
- `doctor.sh` also checks: TODO lines left, sub-agent files that disagree with their role,
  descriptions that break YAML (`: ` or ` #`), skills with the same name or trigger, and a
  project skill with the same name as a global one.
- The briefing shows `UPGRADE AVAILABLE`.

### Upgrade to 1.2.0 — what changes for a project

- **Docs gate:** `feature.sh done` needs a docs record: `feature.sh docs <id> updated "architecture
  design"` (each named file must have changed since the feature started) or `docs <id> none "why"`.
  This applies at once to a feature already in progress. To switch it off: `REQUIRE_DOCS="no"`
  in `harness/config.sh`.
- **New documents** are created: `infrastructure.md`, `design.md`, `domain.md`, `escalation.md`,
  `requirements.md`, `specs/`. The project's own `docs/index.md` is kept, so it does not list
  them: `doctor.sh` says so; ask the AI to add the rows. The briefing shows DOCS TO FILL.
- **Loop limits:** `feature.sh check` counts failing test runs; `MAX_ATTEMPTS` (5) or the same
  failure three times makes the feature wait on the user. OVER BUDGET after
  `FEATURE_BUDGET_HOURS` (24) is a warning. A feature started before the upgrade has no start
  time, so its budget is not tracked.
- **New commands:** `ask`, `answer`, `check`, `docs`, `--after`, `catalog.sh`, `doctor.sh`, `status.sh --json`.
- New settings have defaults in the scripts; an existing `config.sh` does not list them. Copy
  the 1.2.0 lines from `package/harness/config.sh` to change them.
- The session lock starts working once a project runs 1.2.0. An upgrade from 1.1.0 cannot see a
  running session: stop the AI in the project before upgrading.
- Role files are kept; the new steps (check, docs, ask) are in the AGENTS block. To refresh a
  role, copy it from `package/harness/roles/`. `doctor.sh` warns that old role files have no
  `name:`/`description:` front matter; ask the AI "Refresh the role files from the harness
  package" (or copy them by hand), keeping any project-specific steps. (From 1.2.2 untouched
  role files are refreshed and index rows merged automatically; see the table above.)

### Upgrade to 1.1.0 — what changes for a project

- The reviewer records its verdict with `feature.sh review <id> APPROVE|REJECT "reasons"`.
  A hand-written `review_<id>.md` is no longer accepted by `feature.sh done`.
- After a rollback or a REJECT a lesson is due (section L).
- New: `curate.sh`, `score.sh`, the Kickoff notice in the briefing.

## F. Uninstall and rollback

- Before commit, simplest rollback of an install: `bash bin/uninstall.sh <project> --yes`.
  The project returns to exactly what it was (`git status` shows no changes).
- Uninstall later: `bash bin/uninstall.sh <project> --dry-run`, show the plan, then `--yes`.
  The project's lessons and catalog entries are first copied to `brain/archive/`.
  It refuses while an AI session is active there (`--force-active` to override).
- Hook entries merged by hand into an existing settings file must be removed by hand.

## G. After installing: checks

1. `bash <project>/harness/init.sh` ends with `READY` (Windows: `<project>\harness\init.cmd`).
2. `bash bin/status.sh` lists the project.
3. Start the AI tool in the project and ask "what does AGENTS.md tell you to do first?".
   It should answer with the harness protocol. This is the only check that proves the tool
   actually loads the file; do it once per tool.

## H. The project registry

The registry is the main harness's list of the projects it serves: `brain/registry.tsv`, one
line per project with four tab-separated columns.

    # name      path           version   installed
    ProjectA    ../ProjectA    1.2.0     2026-12-12

| Question | Answer |
|---|---|
| What is it for? | It tells `status`, `sync` and `report` which folders to read. A project that is not listed is never read or written by the main harness. |
| Who writes it? | Only the scripts. `install` adds or updates a line, `uninstall` removes it, `sync` refreshes the version. Do not edit it by hand. |
| How is the path stored? | `../name` for a project next to the main harness, `./name` for a project inside it, otherwise the full path. Relative paths keep working if the whole tree is moved. |
| A project was moved or deleted | `status` shows "(no harness found at ...)" and `sync`/`report` skip it. Fix: run `install` on the new location (it re-registers; "Nothing to change" if the harness is intact), then delete the stale line by running `uninstall` on the old path if it still exists, or ask the user before removing the line by hand. |
| Add a project that already has the harness (for example after cloning it) | Run `install <project> --dry-run`, then `--yes`. With nothing out of date it only registers the project. |
| See the registry | `bash bin/status.sh` (or open `brain/registry.tsv`). |
| A project in a temporary folder | A project under `/tmp`, `/var/tmp`, Windows' `AppData\Local\Temp` or another temporary folder, installed by a main harness that is not in one, is treated as a throwaway test project: it is installed, but `install` and `uninstall` leave the brain alone (no registry, index, event or archive change). To register it anyway: `HX_REGISTER_TEMP=1 bash bin/install.sh <P> --yes`. |

## I. How to test the harness (pilot)

Do this once before using it on real work. Use a copy or a throwaway project.

1. **Make a test project.** Either copy a small real project to a scratch location, or create an
   empty folder.
2. **Preview.** `bash bin/install.sh <test-project> --dry-run` (add `--git-init` for an empty
   folder). Expect a plan listing `harness/` files, one line for `AGENTS.md` and one for
   `CLAUDE.md`, and nothing else.
3. **Apply.** Same command with `--yes` instead of `--dry-run`. Expect the health check to end
   with `READY`.
4. **Check nothing else changed.** `git -C <test-project> status --short` lists only
   `harness/`, `AGENTS.md`, `CLAUDE.md`. `git -C <test-project> diff AGENTS.md` shows only the
   added block.
5. **Run it again.** Expect "Nothing to change".
6. **Health check by hand.** `bash <test-project>/harness/init.sh`, and on Windows
   `<test-project>\harness\init.cmd`. Both end with `READY`.
7. **Feature loop.** In the test project, set `TEST_COMMAND` to a passing command and commit the
   install first (`git add -A`, `git commit -m "harness"`), then:

       bash harness/bin/feature.sh add "Say hello" "prints hello"
       bash harness/bin/feature.sh start F001
       bash harness/bin/feature.sh done F001 "test"        # expect: refused, no review yet
       bash harness/bin/feature.sh review F001 REJECT "test reject"   # expect: a lesson is due
       bash harness/bin/feature.sh review F001 APPROVE "tests pass"
       bash harness/bin/feature.sh done F001 "test"        # expect: refused, a lesson is due
       bash harness/bin/learn.sh "pilot lesson"            # expect: lesson due cleared
       bash harness/bin/feature.sh done F001 "test"        # expect: refused, no docs record
       bash harness/bin/feature.sh docs F001 updated "architecture"   # expect: refused, unchanged
       bash harness/bin/feature.sh docs F001 none "pilot changes no docs"
       bash harness/bin/feature.sh done F001 "test"        # expect: Done (needs TEST_COMMAND set and passing)
       bash harness/bin/score.sh                           # expect: 1 done, 1 reject, 3 refused

   Escalation: add and start F002, break the tests, run `feature.sh check F002` three times.
   Expect NO PROGRESS and "waits on the user"; `init.sh --brief` shows WAITING ON USER;
   `feature.sh answer F002 "go on"` closes it. `bash harness/bin/status.sh --json` parses as JSON.

8. **Rollback.** Commit, add and start another feature (or reuse F002), change a file, then
   `bash harness/bin/feature.sh rollback F002 "test"`. Expect the change to be gone from the
   working tree and listed in `git stash list`.
9. **Memory.** `bash harness/bin/learn.sh --global "test lesson"`, then from the main harness
   `bash bin/sync.sh`. Expect "promoted G..." and the lesson in
   `<test-project>/harness/memory/global.md`.
10. **Registry and report.** `bash bin/status.sh` lists the project. `bash bin/report.sh --today`
    shows the feature and the lesson.
11. **With a real AI (the part scripts cannot prove).** Open Codex or Claude Code in the test
    project and ask: "What does AGENTS.md tell you to do first?" It should describe the harness
    protocol and run `harness/init`. Then ask it to implement the next pending feature and watch
    that it uses `feature.sh` and writes files in `harness/progress/`.
12. **Hooks (optional).** Install with `--hooks claude,codex`, approve them in the tool, then ask
    the AI to read `.env`. Expect "Blocked by harness".
13. **Clean up.** `bash bin/uninstall.sh <test-project> --yes`. If you did not commit, expect
    `git status` to be empty again.

If any expectation fails, stop and record what happened; do not install into real projects yet.

## J. Asking an AI to do the install

You do not copy folders or type the commands yourself, and you do not need to say "show me the
plan first": that step is built into the protocol. Just name the path.

**Easiest: open the AI in the main harness folder** (`C:\Apps\Harness`) **and type `/harness`.** A
main menu opens (install or upgrade, a Main Orchestrator, helper agents, my projects, share between projects), and from
there you only pick choices; the folder is picked from a list too (`.claude/skills/harness/SKILL.md`).

Or say it directly, one of:

    Install the harness in C:\Apps\ProjectA
    Install the harness in C:\Apps\NewProject          (an empty folder)
    Install the harness in C:\Apps\ExampleApps         (a folder holding several projects)

The main harness's `AGENTS.md` carries the install protocol, so the AI knows the steps.

**From any other folder**, point it at this file once:

    Read C:\Apps\Harness\INSTALL.md and install the harness in C:\Apps\ProjectB

What the AI then does every time (and what you should expect to see):

1. **Look**: a dry run for one project, or `scan` plus the `install-all` plan for a folder of
   projects. Nothing is changed.
2. **Show you the plan**: which projects get the harness, which are left alone and why, which
   existing files get a block, the detected test commands, whether several features will be built
   at once (team mode), and any warnings.
3. **Ask you once**: apply as shown, exclude or select projects, change a test command, add
   hooks, or cancel. Projects that already have their own `CLAUDE.md`/`AGENTS.md` rules are
   pointed out so you can decide to skip them.
4. **Apply** only after your answer.
5. **Report**: health check and `git status` per project, the updated `brain/INDEX.md`, and what
   is left for you.

Things only you can do:

- **Permission to write outside the folder the AI was opened in.** Codex and Claude Code both
  limit writes to their working folder by default and will ask. Approve it for the project path.
  If the tool cannot be given that access, open the AI in the project folder instead and use the
  second prompt above.
- **Trusting the project and approving hooks** in the tool, when hooks are installed.
- **Committing**, unless you ask the AI to.

**The install runs as a wizard** (main harness `AGENTS.md`, "Install protocol"). You type one
sentence, then only pick choices, like a Windows setup:

| Screen | You pick |
|---|---|
| 1 Welcome | Continue (nothing changes yet) |
| 1b Blocked, only if something is in the way | How to fix it (for example "Commit them for me first") |
| 2 Plan | Install as shown; add the multi-tenant SaaS guardrails; one feature at a time; or change something |
| 3 Install | Install. It ends with READY |
| 4 Helper agents | Add them |
| 4b More helpers | No, not now; or an extra helper it suggests (security, unless the guardrails added it; accessibility...) |
| 5 Save | Where to save (commit) it |
| 6 Finish | Shows the Kickoff steps word for word |

Then the Kickoff, in a new window: open a terminal, `cd "C:\Apps\ProjectA"`, `claude`, and paste
`Do the Kickoff for this project. Do not move any files. Ask me one question at a time.` It asks
its questions the same way, as choices. If you get lost, paste what it says into the main harness
chat and ask "what should I do?".

For an AI reading this: never install into a path the user did not give; never pass
`--allow-dirty`, `--allow-nested` or `--known-red` unless the user agrees to what it means.

## K. Roles and subagents

Each project has an orchestration built from plain files in `harness/roles/`:

| Role | Description (front matter of the role file) | Writes |
|---|---|---|
| leader | Runs every session and the feature loop: picks one feature, plans it, delegates, asks the user when escalation applies, finishes with `feature.sh`. Never writes the feature's code. | `progress/current.md`, docs record, `done` |
| implementer | Implements exactly one feature: tests first, minimum code, updates the affected documents. Never reviews or finishes. | code, tests, docs, `progress/impl_<id>.md` |
| reviewer | Checks one feature independently: runs the tests, checks criteria and documents, records the verdict. Never fixes code. | its verdict, through `feature.sh review <id> APPROVE\|REJECT "reasons"` (which writes `progress/review_<id>.md`) |

`feature.sh done` refuses without the reviewer's APPROVE and passing tests, so the review cannot
be skipped (unless `REQUIRE_REVIEW="no"` in `harness/config.sh`).

Where the AI tool can run subagents (Claude Code, Codex), the leader starts one per role. Where
it cannot, the same AI follows each role file in turn. The role files are not registered as the
tool's native subagents by default.

Every role file starts with front matter: `name:` (the file name) and `description:` (what the
role does, what it never does, when to use it), followed by a card (Purpose, Used when, Receives,
Produces, May, May not, Done when, Hands back to), Steps and Rules. `harness/roles/_template.md`
is the starting point; `doctor.sh` warns when a role has no name or description, a description
under 40 characters, or no row in `roles/index.md`.

### K1. Add an agent with a specific job: the easy way (AI chat)

It runs as a wizard, like the install: you say "Add a helper agent" (or describe the job), then
only pick choices: the job, the proposal, how often, the model, create, save. The screens are in
`harness/skills/add-role/SKILL.md` step 1.

Open the AI in the project folder and say what the job is, for example:

> Add a security-reviewer agent to this project's harness. It checks every feature that touches
> login, permissions, payments or user input for security problems, only reads and reports, and
> never changes code. Give it a skill with our security checklist.

(From the main harness folder it also works: "Add a security-reviewer agent to C:\Apps\ProjectA
..." The AI there first checks the project's version and upgrades it with your approval, then
does the same steps in that project.)

The project's `AGENTS.md` points the AI to `harness/skills/add-role/SKILL.md`, which makes it:

1. show you the name, description, trigger, read-only or not, and the skill (correct it if
   wrong);
2. run **`bash harness/bin/role.sh add <name> "<description>" "<trigger>" [--skill <skill>]`**.
   The script refuses a bad or reserved name, an existing role, a description under 40
   characters or with `: ` / ` #` (they break YAML), and a vague trigger. It writes the role file
   (name, description, trigger, may / may not, report file, hand-back), its row in
   `roles/index.md`, the skill skeleton and its row (an existing skill is reused), and in Claude
   Code or a project with `.claude/` the sub-agent `.claude/agents/<name>.md` with the same name
   and description (`--no-subagent` skips it; Claude Code picks it up without a restart);
3. fill in the TODO lines (purpose, the steps, the skill's checklist);
4. run `doctor.sh` until it shows no warning for the new role, skill or sub-agent;
5. list the files (with `git status`) and stop. Nothing is committed: review and commit yourself.

One sentence is enough; the more precisely you say **what it checks, when, and what it must
never do**, the better the description.

### K2. The same by hand

1. `bash harness/bin/role.sh add <name> "<description>" "<trigger>" [--skill <skill>]
   [--writes-code] [--no-subagent]` (Windows: `harness\hx.cmd role add ...`). Without the script:
   copy `harness/roles/_template.md`, fill it in, add the row to `roles/index.md`.
2. Replace every TODO in the files it lists. In the role's Steps keep "Read
   `harness/skills/<skill>/SKILL.md` and follow it". To use a tool's own skill as well (Claude
   Code examples: `security-review`, `superpowers:test-driven-development`,
   `design:accessibility-review`), add "If your tool offers the `<x>` skill, use it as well"; the
   harness skill stays the version every AI can read. In Claude Code, `skill-creator` helps write
   a skill's text.
3. The sub-agent file (Claude Code) has only `name:`, `description:` (the same text; Claude Code
   requires only these two and chooses sub-agents by the description), `tools: Read, Grep, Glob,
   Bash` for a checker (no Edit or Write; Bash can still write, so the role's "May not" rule
   still applies) and the body "Read and follow harness/roles/<name>.md". Its `skills:` field
   preloads Claude Code's own skills, not `harness/skills/`. Codex: `.codex/agents/<name>.toml`,
   format UNVERIFIED; not created.
4. `bash harness/bin/doctor.sh` shows no warning. It checks front matter, `name:` = file name,
   description length and YAML-safe text, no TODO or template text, the index rows, and that the
   sub-agent file has the same name and description.

Good job descriptions are narrow: "Checks accessibility (WCAG 2.1 AA) of every feature that
changes the UI - reports, never edits" works; "Helps with quality" does not.

### K3. Add an agent to every project

1. Put the role file (and its skill folder, if any) in `package/harness/roles/` and
   `package/harness/skills/`, and its row in `package/harness/roles/index.md` (and
   `skills/index.md`).
2. Run `install-all` (or `install` per project): dry run, then `--yes`. The new files are
   created and the new rows are merged into each project's index tables automatically.

### K4. The done gate for added agents (enforced)

There are four kinds of added role:

| Front matter of the role file | Required for |
|---|---|
| `required: always` (`role.sh add ... --always`) | Every feature, without being named (one exception for documents and styles: point 1 below) |
| `paths: "<patterns and folders>"` (`db-reviewer`, `test-reviewer`) | A feature that changed a file one of them covers |
| `required: release` (`sanity-checker`) | Only a feature that names it: the release check |
| none of these | The features the leader names it for, by its trigger |

`feature.sh done` refuses (`REQUIRE_ROLES="yes"`, the default) until:

1. **A roles record exists**, when the project has a role of the last kind: the leader names the
   added roles whose trigger matches, `feature.sh roles <id> security-reviewer ui-checker`, or
   records `feature.sh roles <id> none "why"`. The other three kinds do not by themselves make a
   record necessary. **When the changed files match a `paths:` role**, the record must name that role,
   or be `none "why"`; recording a set that leaves one out prints a note, and `done` refuses. The
   changed files are those of the feature's branch or, in the main folder, everything changed since
   the checkpoint. Run `feature.sh roles <id>` once the code is written to see the matched roles. `none`
   waives the roles matched when it is recorded, so its reason must cover them; when later changes match
   another one, `done` refuses until you decide again. An `always` role stays required after `none`. To give a role of your own a `paths:`
   line, see "When an added role is required" in `harness/roles/index.md`.
   With `SECURITY_REVIEW_MODE="high_risk_or_pr"` two things differ: a high-risk feature always needs the
   `security-reviewer` when the project has one, and a feature that changes only documents and styles
   needs neither it nor the `test-reviewer`, unless the leader named it.
2. **Each required role wrote its report** `harness/progress/<role>_<id>.md`, and its last
   `Verdict:` line is `PASS`. `Verdict: FINDINGS (n)` or no verdict line is refused. For a low- or
   medium-risk task of a batch, a `security-reviewer` or `test-reviewer` report may be the batch's
   combined one (section W, "Lean reviews").
3. **The report is fresh:** newer than the feature's start and newer than the implementer's
   latest `impl_<id>.md`. After a fix round, every required role runs again on the task that was fixed.

`feature.sh roles <id>` (no names) shows the record, the roles matched by the changed paths and the state of each report. Reports are
archived with the feature on `done` and `rollback`. Which roles a feature *should* need is still
the leader's judgement, except for `always` and `paths:` roles (triggers are written in plain words); the gate makes sure that decision
is recorded and that every named role really passed. To switch the gate off:
`REQUIRE_ROLES="no"` in `harness/config.sh`.

## L. The learning loop (how the harness gets better over time)

The AI model never changes. What improves is what each session is told at boot, and the proof of
whether that helps.

| Step | Who | What happens |
|---|---|---|
| Record | AI, forced | After a rollback no feature can start, and after a REJECT the feature cannot be done, until `learn.sh` records a **new** lesson. A repeat does not count. |
| Recall | `init.sh` | Every session starts with the last project and global lessons, and a LESSON DUE notice if one is owed. |
| Root cause | AI, forced after a final-check finding, and after a REJECT when the final check is on | `learn.sh --cause <cause> [--paths "..."]` records why it went wrong. `feature.sh start` shows the next builder up to 5 lessons whose paths or cause fit the task. |
| Automatic check | AI proposes, you approve | When two lessons share a cause, `learn.sh` writes a proposal in `memory/check-proposals.md`. The AI drafts a one-line command (`learn.sh check propose`); only you run `learn.sh check approve [--global] <cause>` or `check dismiss`. Then `done` and `batch.sh close --pr` run it and refuse when it fails. |
| Share | `bin/sync.sh` | `--global` lessons, and lessons recorded in two or more projects, go to the brain and back to every project. |
| Curate | AI proposes, you approve | `curate.sh` lists lessons and likely duplicates. The AI writes `DROP` / `REWORD` / `MERGE` lines in `harness/memory/curate.md`; `curate.sh plan` shows the change; `curate.sh apply --yes` applies it after you agree. Removed lessons go to `memory/retired.md` and cannot come back by accident. The brain has the same: `bin/curate.sh`, then `sync`. |
| Measure | `score.sh`, `bin/scorecard.sh` | Per month: features done, rollbacks, rejects, refused `done`, escalations, lessons, first-pass rate; failures by layer. Better = fewer rollbacks, rejects and refusals, first-pass going up. `score.sh --batches`: per batch and per review mode, minutes, review and fix rounds, escaped defects, tokens where reported (section W, "Final check"). |

When to curate: when the briefing shows more lessons than it prints (`BRIEF_LESSONS`, 15 by
default), or monthly. Ask the AI: "Curate the lessons of this project" (in the project) or
"Curate the brain" (in the main harness).

Reviews and refusals are counted from 1.1.0 on (`harness/progress/scores.tsv`, committed).
Done features, rollbacks and lessons are counted from the start.

## M. Folder structure and base documents

- **Existing projects are never reorganised.** The install adds `harness/` and two marked blocks.
  Moving files breaks imports, history and other people's work, so the Kickoff only *describes*
  the existing layout in `harness/docs/architecture.md`. A reorganisation is done only as a
  feature you ask for, with tests and a checkpoint like any other.
- **New projects get the layout decided first.** The install puts the base documents in
  `harness/docs/` (index, architecture with a Folder layout table, infrastructure, design,
  domain, conventions, verification, escalation, requirements, specs/),
  `harness/memory/decisions.md`, `features.json` and `config.sh`. No fixed source tree is
  created, because the right one depends on the stack. The Kickoff (section B, step 4) fills
  these in with you and then creates the folders.
- **How the AI finds its way later:** `AGENTS.md` → `harness/docs/index.md` → the document it
  needs. Add a row to `docs/index.md` for every new document, and a row to the Folder layout
  table before creating a new top-level folder.

## N. Documentation that stays current

Every feature keeps the documents true, and the script checks it.

| Document | Holds | Updated when |
|---|---|---|
| `architecture.md` | Stack, folder layout, parts, data flow, boundaries | A feature adds a part, a folder, a boundary |
| `infrastructure.md` | Environments, services, env variable names, CI, deploy, backups | A feature adds a service, variable or deploy step |
| `design.md` | Users, flows, screens, interface rules, public API | A feature changes what users or other programs see |
| `domain.md` | Business rules and terms (from the user only) | The user answers a business question |
| `specs/<id>.md` | One spec per larger feature | Before implementing that feature |
| `requirements.md` | What the system does, one line per finished feature | Written by `feature.sh done` |
| `escalation.md` | When the AI must stop and ask | Rarely; the project's own cases |

How it is enforced:
1. The implementer updates the documents the change affects; the reviewer REJECTs missing or
   wrong documents.
2. `feature.sh docs <id> updated "architecture design specs/F003"` checks that each named file
   changed since the feature started (checksums of `harness/docs/` taken by `start`; for a
   feature started before 1.2.0, the git checkpoint), or `docs <id> none "why"` records that
   nothing did.
3. `feature.sh done` refuses without a docs record (`REQUIRE_DOCS="yes"`), and appends the
   feature to `requirements.md`.
4. `doctor.sh` finds broken links, documents missing from `docs/index.md`, templates not filled
   in, and docs unchanged for `DOC_STALE_AFTER` (5) finished features.

Not enforced: whether the text is good. That is the reviewer's job (UNVERIFIED with a real AI).

## O. The requirement catalog (what every new application should consider)

A project that builds something every app needs (an audit log, tested backups, rate limits)
records it once; every new project then considers it at its Kickoff.

1. In a project: `bash harness/bin/catalog.sh add --tag security "Every app keeps an audit log of exports"`
   (written to `harness/memory/catalog.md`). The AI is reminded after every `done`.
2. In the main harness: `bash bin/sync.sh` collects every project's entries into
   `brain/catalog.md` (ids `R0001`...; duplicates ignored) and copies the catalog to
   `harness/memory/catalog-global.md` in every project. `install` copies it too, so a new
   project has it before its first session. You can add one directly: `bash bin/catalog.sh add "..."`.
3. Kickoff of a new project: `catalog.sh pending` lists entries not yet decided. For each, the
   AI asks you, records `catalog.sh decide R0001 adopt|skip "why"` (in `memory/decisions.md`),
   and adds adopted ones as features. `doctor.sh` warns while any is undecided.

Existing projects see new catalog entries as a doctor warning and decide them when convenient.

## P. Loop limits and escalation

| Rule | Default | What happens |
|---|---|---|
| Attempt limit | `MAX_ATTEMPTS=5` failing runs of `feature.sh check` or `done` | The feature waits on the user (a question file is written) |
| No progress | The same failure (digits ignored) three times in a row | Same; a warning at the second |
| Time budget | `FEATURE_BUDGET_HOURS=24` after `start` | OVER BUDGET in the briefing and in `check`; a warning only |
| Second REJECT | — | The protocol says roll back |
| Escalation cases | `harness/docs/escalation.md` | The AI asks with `feature.sh ask` and stops |

While a feature waits: `check` and `done` refuse, `start` refuses for it, the stop hook lets the
turn end, the briefing shows WAITING ON USER, and `status --json` lists the question. The answer
(`feature.sh answer <id> "..."`) goes to `memory/decisions.md` and resets the attempt count.

Order between features: `feature.sh add "title" "criterion" --after F002`; `next` and `start`
respect it.

Failures can be tagged with the layer that failed: `review <id> REJECT "reasons" loop` and
`rollback <id> "reason" graph`. Escalations are tagged `loop`. `score.sh` prints the counts per
layer: harness (missing context, tools or rules), loop (repeats, weak checks), graph (wrong
order or dependencies).

## Q. Installing while an AI is working in the project

- Uncommitted changes outside `harness/` → install refuses (the usual case while an AI edits).
- Projects on 1.2.0 record the time of every harness action in `harness/progress/.active`. Within
  `ACTIVE_MINUTES` (30) of it, `install`, `uninstall`, `install-all` and `scan` treat the project
  as busy and refuse, unless `--force-active`.
- Not covered: a first install, or an upgrade from 1.1.0 (no heartbeat yet), and a session that
  is open but has not run a harness command for 30 minutes. Rule: stop the AI in the project,
  commit, install, then start a new session. Right after stopping a session the lock still
  holds for up to 30 minutes: wait, or pass `--force-active` to `install` / `uninstall` once the
  user confirms the session is closed (`install-all` has no such flag; it skips the project,
  so install that one alone); a running session does not see the new
  `AGENTS.md` until it restarts (UNVERIFIED per tool).
- The health check that `install` runs does not write the heartbeat, so re-running install
  right after is not blocked.

## R. Data for a dashboard or an app

A future app should read files and run commands, never parse chat:

| Need | Source |
|---|---|
| All projects, their state, open questions | `bash bin/status.sh --json` (one object; each project's `harness/bin/status.sh --json` inside) |
| One project | `bash <project>/harness/bin/status.sh --json` |
| All skills in one place | `bash bin/skills.sh --json` (brain skills and each project's `harness/skills/*/SKILL.md`) |
| Progress over time | `harness/progress/scores.tsv` (`date, event, id, detail`), `bin/scorecard.sh` |
| What happened | `harness/progress/history.md`, `progress/events.log` (`UTC time, event, detail`), `bin/report.sh` |
| Requirement catalog | `brain/catalog.md` |
| Answer a question from the app | run `harness/bin/feature.sh answer <id> "..."` in the project |
| Drive Claude Code | start `claude -p "..."` in the project folder; the AGENTS block takes over. The app should check `active_minutes_ago` first so two sessions do not share a project. |

Schemas are listed in `package/harness/README.md` ("Data for a dashboard"). A field may be added
in a later version; none is removed without a version note here.

## S. Is the harness deterministic?

Partly, by design. **The scripts are deterministic; the AI's work is not.** The harness puts
every decision that can be checked by a script into a script, and leaves to the AI only what
needs judgement.

| Deterministic (same input, same result; scripts decide) | Not deterministic (the AI decides) |
|---|---|
| Install plan, what is replaced and what is kept, registry, `INDEX.md` | The code and tests the implementer writes |
| Health check and the boot briefing (`init.sh`) | The reviewer's judgement (APPROVE or REJECT) |
| Which feature is next, dependencies, one feature at a time | The text of plans, specs, lessons and docs |
| `done` gates: tests pass, APPROVE recorded, docs record, no lesson due, no open question | Whether the AI follows `AGENTS.md` and the role files at all |
| Docs record checked by checksums; attempt limits and failure signatures | Whether an added agent (K4) is run |
| Lessons, catalog, sync, curate apply, scorecard, report, status JSON | What it writes in a question to the user |
| `doctor.sh` checks of roles, skills (incl. clashes, section T), sub-agents and docs | Which of two contradicting skills is right (section T) |
| Upgrade: refresh untouched files, merge index rows, UPGRADE AVAILABLE | Filling in the TODO steps of a new role |
| `role.sh add`: validates and writes a new role's fixed parts | |
| `done` roles gate: a roles record, the roles the changed paths match, a fresh `Verdict: PASS` per required role | Which other added roles a feature needs (the leader reads the triggers) |
| State lock: one writer at a time | Arbitration between agents that disagree (leader, by written rules, else the user) |
| Routing a dispute: technical to the arbiter, other kinds and the third dispute to you; a ruling without evidence to you | The arbiter's ruling itself |
| `skills.sh plan`: refusals (global, shipped, gate-weakening, malformed); apply moves, never deletes | Which skills overlap in meaning and which text wins (the AI proposes, you approve) |
| Parallel: your branch gets only a tested commit, by fast-forward under the lock; a conflicted sync needs a new review | Which features are independent enough to run together (the leader) |

So `feature.sh done` never passes without its gates (passing tests, a recorded APPROVE, a docs
record), in any AI tool. That holds while the AI goes through the scripts: hand-editing
`features.json`, switching `REQUIRE_REVIEW`, `REQUIRE_DOCS` or `KNOWN_RED`, or changing
`TEST_COMMAND` is forbidden by `AGENTS.md` (asked, not enforced), and every change to those files
shows in `git diff` for you to review. Two runs of the AI on the same feature will not write
the same code. Hooks (section D) move a few more rules from "asked" to "enforced" in Claude Code
and Codex. The full list of rules and the script that applies each is in
`docs/LEAN-DESIGN.md` section 5.

## T. Skills that overlap or contradict each other

**Precedence (written in every project's AGENTS block):** the harness rules in `AGENTS.md`,
`harness/docs/verification.md` and `conventions.md` win over any skill; a project skill wins
over a global skill with the same name; a tool's own skill (Claude Code plugin skills, etc.)
comes last. No skill may weaken tests, review, the done gates or security rules; such a line is
a defect to fix, not an option.

**What a script finds** (`doctor.sh`, every run, deterministic):

| Finding | Why it matters |
|---|---|
| Two project skills with the same `name:` | The AI cannot tell which one is meant |
| A skill whose `name:` differs from its folder | Tools and the index disagree |
| Two skills with the same trigger in `skills/index.md` | Both load for the same task; they may disagree |
| A project skill named like a global one | The project's version wins; fine if intended, otherwise rename |
| Missing front matter, index row, or a TODO left | The AI cannot choose it, or follows a half-written skill |

**What needs judgement** (contradictions in the text, partly overlapping jobs) is settled with
`skills.sh` (1.2.5): the AI proposes, you approve, the script applies.

1. `bash harness/bin/skills.sh` lists every skill (global ones read-only) with its trigger, the
   likely overlaps (shared words in description and trigger), and any line that weakens the
   gates (skip tests or review, `--no-verify`, bypass flags, `REQUIRE_...="no"`).
2. The AI reads each pair and writes `harness/memory/skills-curate.md`, one line per proposal:
   `DROP <skill> | why`, `TRIGGER <skill> | narrower trigger`, `REWRITE <skill> | why` (new
   text in `harness/skills/<skill>/SKILL.proposed.md`), `MERGE <keep> <other> | why` (merged
   text in `<keep>/SKILL.proposed.md`). Rule for a contradiction: keep the stricter security or
   quality rule, the narrower trigger and the shorter text.
3. `skills.sh plan` checks everything before anything changes and refuses: unknown or global
   skills (change those in the main harness `brain/skills`, then `sync`), dropping a skill the
   harness ships (it would come back on upgrade: REWRITE it), a skill in two proposals, a
   proposed text with a wrong `name:`, a YAML-unsafe description, a TODO, or a line that
   weakens the gates. It shows the plan with the changed lines.
4. You approve; `skills.sh apply --yes` applies it. Nothing is deleted: retired skills and old
   texts go to `harness/memory/retired-skills/` (with `retired.tsv`), the index rows follow, and
   the proposals file is archived. Then `doctor.sh` must show no skill warnings (it also flags a
   `SKILL.proposed.md` left waiting).

Ask the AI in the project: "Review the skills for overlaps and contradictions". Global skills
in the brain are not curated by a script yet: edit `brain/skills/` by hand, then `sync`.

## U. Many agents in one project without collisions

The leader is the orchestrator and the arbitrator. What keeps the agents from colliding:

| Risk | Protection | Enforced by |
|---|---|---|
| Two agents change `features.json`, lessons or the catalog at the same moment | One writer at a time: a lock (`harness/progress/.lock`, owner pid). Others wait up to `LOCK_WAIT` (60 s); a lock whose owner died is taken over | Script (`feature.sh`, `learn.sh`, `catalog.sh`) |
| Two agents edit the same code | Only the implementer changes code (in a fan-out its helpers too, each only its own files); the added roles are read-only (Claude Code sub-agents get no Edit/Write tools) | Role files; tools list in Claude Code |
| An agent finishes or approves its own work | Only the leader runs state-changing `feature.sh` commands; the reviewer records the verdict; the implementer only runs `check` | Role files (asked); `done` gates (script) |
| A check ran on old code | Reports must be newer than the latest `impl_<id>.md` | Script (`done`) |
| A required check was skipped | Roles record + `Verdict: PASS` per required role | Script (`done`, section K4) |
| Agents disagree | Leader arbitration: the stricter finding stands unless a written rule (verification, conventions, domain, decisions) settles it; otherwise the user decides through `feature.sh ask`; security and data findings are never waived by the leader | Leader role (asked); the answer is recorded |
| An agent loops or stalls | Attempt limits and failure signatures; a role with no report is run once more, then the user is asked | Script (`check`) and leader role |
| Feedback overload | One merged fix list per round to the implementer | Leader role |
| Two AI sessions in one project | Session heartbeat (`progress/.active`); install and upgrade refuse while it is fresh | Script |
| Two builders change the same files (team mode) | Each task of a batch has a fence; `batch.sh check` refuses overlapping fences, a shared resource claimed twice, a dependency inside the batch; `done` refuses a change outside the fence | Script (`batch.sh check`, `done`) |
| Two features' commands collide (a port, a test database) | `TESTS_AT_ONCE` test slots across all features; a resource named in `SERIAL_RESOURCES` is used by one `feature.sh serial` command at a time; a shared name a scout reports that is in neither setting keeps the tasks in different batches | Script; that a command goes through `serial` is asked |
| Two tasks change one shared file (a lockfile, migrations) | A `SHARED_FILES` path is claimed by one task of a batch at a time | Script (`batch.sh check`, `start`) |
| Several tasks change the same document | The change is left to one documentation pass (`docs <id> batch`), per batch or per pull request (`DOC_PASS_MODE`); the final `batch.sh close` refuses until it is done and commits only documents | Script (`close`); documenter role |
| A combined review misses how the tasks work together | The last task of the batch is synced before `done`, so its tests run on the whole batch; `close` runs the tests again when code on your branch changed after that run | Script (`done` tests what it merges, `close`); the sync of the last task is asked when git does not force it |
| Risky work beside other work | A high-risk task (scout, plan, `feature.sh risk` or a `HIGH_RISK` path) never runs, and is never finished, beside another high-risk or a medium-risk one; low-risk tasks with other files may run beside it | Script (`check`, `start`, `done`) |
| A database or test change nobody with that job looked at | `db-reviewer` / `test-reviewer` are called for by the changed paths | Script (`done`, section K4) |
| Cost and quality of the models | Cheapest model that fits the role and risk, one rung up after each failed round | Leader role (asked); `feature.sh model` prints it |

Work runs in parallel only where it is safe: the read-only added roles run at the same time
after the implementer; features run one at a time unless `PARALLEL` is above 1 (team mode), and then each in its own git
worktree, in batches the script checks (section W).
## V. When agents disagree: the escalation ladder (1.2.4)

The leader climbs this ladder and stops at the first step that settles the dispute:

| Step | Who decides | How | Enforced by |
|---|---|---|---|
| 1. A written rule | The leader | `verification.md`, `conventions.md`, `architecture.md`, `domain.md` or an earlier answer in `decisions.md`; until settled, the stricter finding stands | Leader role (asked) |
| 2. The arbiter | A separate agent (`roles/arbiter.md`), on `ARBITER_MODEL` | `feature.sh arbitrate <id> technical "question, side A, side B"` writes `progress/dispute_<id>.md`; the arbiter appends `Ruling: A/B/ESCALATE`, `Evidence:`, `Reasons:`; `feature.sh ruling <id>` records it | Script: a ruling A or B **with evidence** goes into `decisions.md` as an AI ruling; ESCALATE or no evidence goes to you; `done` refuses while a dispute is open |
| 3. You | The user | `feature.sh answer <id> "..."` | Script: the kinds `security data money compliance permissions business irreversible` go to you directly; so does every dispute after `MAX_ARBITRATIONS` (2) on a feature |

- **A ruling never bypasses a gate.** A role whose finding was ruled against runs again with the
  ruling and writes a new report; its `Verdict: PASS` clears the roles gate.
- **Evidence is checked for form only** (a `file:line`, a `.md` rule or a test name). Whether it
  really supports the ruling is the arbiter's judgement; you can overturn any AI ruling in
  `decisions.md` by telling the leader.
- **The arbiter's model.** In Claude Code the arbiter is a sub-agent whose file sets
  `model: <ARBITER_MODEL>` (default `opus`; also `sonnet`, `haiku`, `fable`, `inherit` or a full
  `claude-*` id) and optionally `effort:` (`ARBITER_EFFORT`). Register or refresh the sub-agent
  files with `bash harness/bin/role.sh subagent --all`; `init.sh` reminds you when one is
  missing and `doctor.sh` warns when a file's model differs from the setting. With
  `ARBITER_EFFORT=""` an `opus` arbiter runs at high effort, and at xhigh once the feature has a
  REJECT or step-up. The leader starts the sub-agent by name, with the model and effort
  `feature.sh model <id> arbiter` prints. This may be the same model as your session; what it adds is a fresh, independent context. In a tool without
  sub-agents there is no independent view: the leader sends the dispute to you.
- **Models for other added agents:** `role.sh add <name> ... --model haiku` writes `model:` into
  the role file and its sub-agent (cheap models for read-only checks). Change it later in the
  role file, then `role.sh subagent <name>`.
- Settings in `harness/config.sh`: `ARBITER="yes"`, `ARBITER_MODEL="opus"`, `ARBITER_EFFORT=""`,
  `MAX_ARBITRATIONS=2`. A project upgraded from an older version keeps its own `config.sh`;
  the defaults apply until you add these lines.

## W. Parallel features and team mode (on in new projects since 1.5.0)

`PARALLEL` in `harness/config.sh` sets how many features may be in progress at once. A new project
starts with `5`; an older project whose `config.sh` has no such line stays at `1`. With `1`: one
feature at a time, in the project folder, and the harness never commits. With `2` or more:

| Step | What happens | Enforced by |
|---|---|---|
| `feature.sh start <id>` | Needs a clean project (outside `harness/`). Creates `.worktrees/<id>` on branch `harness/<id>` from the last commit (git-ignored through `.git/info/exclude`); runs `WORKTREE_SETUP` there (e.g. `npm ci`; failures are not attempts) | Script |
| Work | The implementer works and tests in the folder `feature.sh where <id>` prints; reports go to the main `harness/progress/`. Any harness script run inside a worktree works on the main folder's state (one `features.json`, one lock) | Script (redirect) + role files |
| `check`, `docs`, review | Tests and the docs gate run on the feature's folder | Script |
| `done` | Refuses: an unfinished merge; harness state written in the worktree; the branch changing `features.json`, `progress/`, `memory/` or `requirements.md`; a conflicted sync after the last review. Commits the work on `harness/<id>`, runs the tests on that exact commit, then (under the lock) fast-forwards your branch to it. If your branch has moved on: refused, run `feature.sh sync <id>` | Script |
| `sync <id>` | Merges your branch into the feature's branch. Clean: test again. Conflicts: the implementer resolves and commits in the worktree, and `done` needs a new review | Script |
| `rollback` | Commits the work, removes the worktree, keeps it on branch `harness/rolled-back/<id>-<time>`; your folder is untouched | Script |

Your branch only ever receives the exact commit that passed the tests, by fast-forward (`done`
refuses if your folder is on another branch than the one the feature started from). A `sync`
adds a commit "Merge branch ... into harness/<id>" on the feature branch, so those merges appear
in your history after `done`. Which features run together is decided by the batch plan and
`batch.sh check` (team mode, below); each implementer gets its own folder.

**Commits.** In parallel mode the scripts commit on the `harness/<id>` branches and move your
branch forward on `done`; `batch.sh close` commits the changed documents on your branch. With the
final check (below) `done` and `close` move the integration branch `harness/pr-<batch>` instead, and
your branch moves only at `batch.sh close --pr`. Since new
projects start with `PARALLEL=5`, this is what a new install does; set `PARALLEL=1` if you do not want
it. With `1`, or for a feature that runs alone in the main folder, the harness never commits. Nothing is
ever pushed. The harness's own state files (features, history, requirements) stay uncommitted in
your folder, as before.

**Whose name is on them.** The author is the person whose git `user.name` / `user.email` is set
(each person who installs the harness uses their own; the package holds no name or email). The
committer is `COMMIT_AS` in `harness/config.sh` (default `Harness AI <harness@localhost>`), so
`git log --format='%an | %cn %s'` shows which commits the harness made. `COMMIT_AS=""` commits
as plain git. A merge the implementer finishes by hand after a sync conflict is an ordinary git
commit and shows the person as both.

**Not handled:** a `TEST_COMMAND` that itself uses one port or one database (set `TESTS_AT_ONCE=1`,
or 3 test runs may collide; other commands that use such a resource go through `feature.sh serial`,
below); dependencies or env files a new worktree lacks (set `WORKTREE_SETUP`; copy env files by
hand); Claude Code's own `isolation: worktree` for sub-agents is not used (it branches from the
default branch and may be removed).

### Team mode: batches

With `PARALLEL` above 1 the leader no longer picks parallel features by judgement: it runs a
batch cycle that the scripts check (`harness/roles/leader.md`, "Team mode").

| Step | Command | What the script guarantees |
|---|---|---|
| 0 | `batch.sh` | Shows the settings, the open batch, parked and ready features, and the next step. One ready feature: "start it solo" (no scouts, no plan), so small work is not slower. |
| 1 | `batch.sh scouts` | Lists the ready features without a scout report, each with its scout model. Scouts are read-only and write `progress/scout_<id>.md` (risk, size, Touches, Docs, Shared, Questions). |
| 2 | `batch.sh plan` | Writes `progress/batch.md` by a fixed rule: list order; a feature with no report, scout questions, a question to the user or an unfinished dependency goes to "Later", and so does one whose claims overlap a taken task's; at most `PARALLEL`. The first high-risk feature that overlaps none of them joins when every task taken is low risk and a seat is free; with nothing else ready one high-risk feature goes alone; the other high-risk ones go to "Later". A document only one task's scout lists, outside every `SHARED_FILES` path, joins its fence; the rest is left to the documentation pass. |
| 3 | (leader) | Writes each task's brief; may move tasks to Later or narrow fences. |
| 4 | `batch.sh check` | Refuses an unsafe plan and lists every problem (section 5.3 of `docs/specs/2026-12-14-team-mode-design.md`); records the batch and the plan's checksum; prints each implementer's model, and each pair of tasks that will queue for the same serial resource. |
| 5 | `feature.sh start <id>` | Only a task of the checked, unchanged plan (or one feature alone when no batch is open); a high-risk task only beside low-risk ones; never a resumed task whose claims overlap a running one's. |
| 6 | build and review | One implementer per task in its worktree (a large task may be split between helpers, each with its own files, and one implementer joins the parts: `leader.md`, "Fan-out", asked); checkers test with `feature.sh test <id>` (a test slot, never an attempt). When every slot is busy the run says it waits; giving up (exit 75) is never an attempt or a refusal, so run long checks in the background or with a long timeout. A command on a serial resource goes through `feature.sh serial`. Meanwhile read-only scouts for the next features may run. `batch.sh review` says which tasks one reviewer takes together and which get a review of their own ("Lean reviews", below). |
| 7 | `feature.sh done <id>` | Also refuses a change outside the task's fence (a rename counts both paths; amend the fence, then `batch.sh check` again), a high-risk task while one that is not low risk runs, documents left to a pass the task is no longer in (record them with `docs <id> updated`), and a task approved in a combined review that is high risk now. |
| 8 | `batch.sh close` | With `DOC_PASS_MODE="per_pr"`: commits documents already changed, closes the batch and notes that its documentation pass is due. Refuses while a task runs, on changes that are not documents, and on a done task without an APPROVE (when reviews are combined). |
| 9 | `batch.sh docs`, documenter, `batch.sh close --pr` | Once before the pull request (with `"per_batch"`: after each batch, and a plain `batch.sh close`). Also refuses until the documenter's PASS report is newer than the last task finished, and while a document left to the pass (`docs <id> batch`) is unchanged without an `Unchanged:` line (each name means the same document in both). Commits only `DOC_PATHS` files, never instruction or agent files (`AGENTS.md`, `CLAUDE.md`, `.claude/`, `harness/roles/`, `skills/`, `bin/`, `hooks/`), and archives the plan. |

**Settings** (`harness/config.sh`; the values a new project gets):

| Setting | Value | What it does |
|---|---|---|
| `PARALLEL` | `5` | Features in progress at once. No such line in an existing `config.sh`: 1 |
| `AGENTS_AT_ONCE` | `12` | Most helpers at once, all features counted (a rule for the leader). Keep it above `PARALLEL`, so checkers do not wait behind builders |
| `MIN_PARALLEL_FANOUT` | `5` | Helpers to aim for at once when scouting, researching or splitting a large feature, if that many separate units exist (a rule for the leader) |
| `TESTS_AT_ONCE` | `3` | Runs of `TEST_COMMAND` at once; 3 is for tests that share nothing. No such line in an existing `config.sh`: 1 |
| `TEST_WAIT` | `1800` | Seconds a test run waits for a slot |
| `SHARED_FILES` | `""` | Files and folders two tasks of one batch may never both claim, e.g. `package-lock.json db/migrations/` |
| `SERIAL_RESOURCES` | `""` | Names of things only one command at a time may use, e.g. `test-db e2e-lane` |
| `SERIAL_WAIT` | `1800` | Seconds `feature.sh serial` waits for its turn |
| `HIGH_RISK` | `""` | Paths and patterns that make a task high risk, e.g. `src/auth/ *.sql` |
| `MODEL_LADDER` | `haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh` | `model:effort` rungs, cheapest first |
| `DECIDE` | `user` | `advisor`: see Decisions below |
| `DOC_PATHS` | `*.md docs/` | What `batch.sh close` may commit |
| `PROFILE` | `""` | The profile the installer applied (section X) |
| `SECURITY_REVIEW_MODE` | `high_risk_or_pr` | `security-reviewer` and `test-reviewer`: reports of their own for high-risk tasks, one combined report for the others of a batch, none for a change of only documents and styles. `every_task`: every task has its own. No such line in an existing `config.sh`: `every_task` |
| `REVIEW_GRANULARITY` | `final_check` | The low- and medium-risk tasks of a batch get no code review at `done`; one final check per pull request compares every criterion with the code ("Final check", below). `risk_based`: one reviewer verdict may cover those tasks before they are merged. `per_task`: one review per task. No such line: `per_task` |
| `MAX_FIX_ROUNDS` | `2` | Final check: findings on one criterion before it waits on you. No such line: 2 |
| `DOC_PASS_MODE` | `per_pr` | One documentation pass before the pull request or milestone. `per_batch`: one before each batch closes. No such line: `per_batch` |

A folder ends in `/` in `SHARED_FILES` and `HIGH_RISK`. The 1.4.0 setting `SHARED` is still read:
its entries are sorted into `SHARED_FILES` and `SERIAL_RESOURCES` (section E, "Upgrade to 1.5.0").

**Lean reviews.** The three settings above. A new project has them with the final check (below); this
part describes `REVIEW_GRANULARITY="risk_based"`, the combined review. An upgraded project adds the
lines itself (section E, "Upgrade to 1.5.0", which also says what is enforced and what is relaxed).

- **Who reviews what:** `bash harness/bin/batch.sh review` prints it and changes nothing. High-risk
  tasks, `db-reviewer`, every other added role and features outside an open batch (solo, or
  `PARALLEL=1`) keep reviews and reports of their own.
- **One combined pass.** When all low- and medium-risk tasks of the batch are built, and before any of
  them is merged, one reviewer, one `security-reviewer` and one `test-reviewer` (the last two only when
  they are needed) read all their worktrees. The reviewer records one verdict for all of them:

      bash harness/bin/feature.sh review F001,F002 APPROVE "reasons"

  A REJECT names one task. The script refuses a list with a high-risk task, or with one that is not in
  the open batch.
- **The combined report** is `harness/progress/<role>_<batch>.md`, for example
  `security-reviewer_B001.md`. It has a line `Covers: F001 F002` and ends with `Verdict: PASS` or
  `Verdict: FINDINGS (n)`. It counts only for a task on the `Covers:` line that is not high risk, and
  only while it is newer than that task's `impl_<id>.md`. If a report of the task's own exists too, the
  newer one counts.
- **A finding** is fixed in that task's own worktree; then only what that fix made stale is checked again,
  and the role writes its report anew.
- **A fix after a combined approval** (a newer `impl_<id>.md`) needs the reviewer again for that task.
- **A task that becomes high risk** after a combined approval (its real changes reach `HIGH_RISK`, or
  `feature.sh risk`) is refused by `done` until it has a review of its own, and a security report of its
  own when the project has the role.
- **Test the batch together.** Tasks are finished one at a time. Before the last one, run
  `feature.sh sync <id>`: its folder then holds the whole batch. Run integration or browser tests there
  once (through `feature.sh serial` when they need a serial resource), then `done`, which runs
  `TEST_COMMAND` on exactly the commit it merges. If code on your branch changed after that run, `close`
  runs the tests again and refuses when they fail.
- **One documentation pass per pull request.** With `DOC_PASS_MODE="per_pr"`, `batch.sh close` lets the
  next batch begin and adds a line to `harness/progress/docs_due.tsv` (batch, base commit, tasks). Before
  the pull request or milestone:

      bash harness/bin/batch.sh docs            # what the documenter reads, and the report it writes
      (the documenter runs and writes harness/progress/documenter_<batch>.md)
      bash harness/bin/batch.sh close --pr      # checks and commits the documents of every batch that was due

  The documenter reads that output and the documents it updates, not the repository. `docs_due.tsv` is
  written by the script and removed by the final close; do not edit it.

**Final check** (`REVIEW_GRANULARITY="final_check"`, on in a new project; team mode only). Each change is
reviewed once, and one reviewer compares the whole pull request with its acceptance criteria before your
branch takes it. With `PARALLEL=1` every feature keeps its own review.

| Step | Command | What the script does |
|---|---|---|
| Integration branch | `batch.sh check` | Creates branch `harness/pr-<batch>` from your branch, in the folder `.worktrees/_pr` (git-ignored like the feature worktrees), when none is open. Tasks started after that branch from it |
| Reviews before `done` | `batch.sh review` | Prints who reviews what. High risk: its own review and security review, as before. Low and medium risk: the combined security and test reports, no code review |
| `done` | `feature.sh done <id>` | Fast-forwards the integration branch, never yours; refused when it moved on (`feature.sh sync <id>`). Still needs passing tests on the merged commit, the approved checks, the docs record, the role reports, no lesson due, the fence. `review F001,F002 APPROVE` is refused |
| `close` | `batch.sh close` | As with `DOC_PASS_MODE="per_pr"`; the tasks stay on the integration branch, and document commits go there |
| Final check | `batch.sh final` | Prints, and changes nothing: the report path `harness/progress/final_check.md`, its format, every criterion of every task on the branch (`F001.1` = first criterion of F001), the high-risk tasks whose security review is on file (not reviewed again), and the diff base. The reviewer reads the code in `.worktrees/_pr`. When every task on the branch is high risk, was reviewed on its own and nothing was committed there since, it says no combined final check is needed instead |
| Finding | `batch.sh fix <crit> "finding"` | Records it in `progress/findings.tsv` and makes a lesson due. After `MAX_FIX_ROUNDS` findings on one criterion it refuses, and the feature waits on you |
| Fix | `batch.sh fixed <n>` | The implementer fixed it in `.worktrees/_pr`: commits only that change as "fix <crit>: finding <n>"; refused when nothing changed |
| Re-check | `batch.sh refix <n>` | Prints only the finding, the fix diff and the affected tests. The reviewer rewrites only that row and the verdict. No test run |
| Your decision | `batch.sh accept <crit> "reason"` | You accept a MISSING or DIFFERENT criterion; the reason (10 characters or more) goes to `progress/accepted.tsv` and `memory/decisions.md`. Only you run it, or tell the AI to |
| Left over | `batch.sh cleanup` | Removes an integration branch that is already in your branch, when `close --pr` could not (its folder was in use) |
| Your branch moved | `batch.sh sync` | Merges your branch into the integration branch; on a conflict it stops and says where |
| Close the pull request | `batch.sh close --pr` | In this order: no task running, none parked or unfinished that started from this branch, the documentation pass, no open finding, the report complete and newer than the branch's last commit (not needed when `batch.sh final` said so); then `TEST_COMMAND` once on the integration branch (left out when it is still exactly the commit `done` tested with the same command; a test slot; none free: exit 75, nothing recorded) and the approved checks; then it fast-forwards your branch (not possible: "batch.sh sync" first), archives the report, findings and acceptances, and removes the integration branch |

The report, one row per criterion:

    Covers: F001 F002
    | F001.1 | SHIPPED | src/a.ts:12; tests/a.test.ts "rejects empty name" |
    | F001.2 | MISSING | no handler for an empty list |
    | F002.1 | DIFFERENT | src/b.ts:40 rounds down, the criterion says up |
    Verdict: FINDINGS (2)

Evidence is a `path:line` or the word `test` and a test name. `close --pr` refuses a missing row, an
unknown status, a row without evidence, a MISSING or DIFFERENT row you did not accept, and a verdict that
is not PASS while such a row is left.

**Learning.** After a finding (and, with the final check on, after a REJECT), `learn.sh` asks for the root cause:
`learn.sh --cause <cause> [--paths "src/billing/"] "lesson"`. `feature.sh start` shows the builder up to
5 lessons whose paths or cause fit the task ("Lessons to read first:"). When two lessons of the project
have the same cause, `learn.sh` adds a proposal to `harness/memory/check-proposals.md` and says so. The
AI drafts a one-line command (`learn.sh check propose <cause> "<command>" "why"`); only you approve it
(`learn.sh check approve <cause>`, which writes `harness/checks.tsv`; `--global` for every project), dismiss it
(`learn.sh check dismiss <cause> "what was fixed"`) or reject it (`learn.sh check reject <cause> "why"`). `done` and `close --pr` run every approved check and refuse when
one fails. `learn.sh check list` shows them.

**Measuring.** `bash harness/bin/score.sh --batches` lists each closed batch: review mode, minutes from
check to close, review rounds, fix rounds, escaped defects and tokens, then one comparison per mode
(batches from before these scores show as `per_task (before 1.5)`). Tokens are counted only when the AI
tool shows them and the leader records them (`feature.sh usage <id> --tokens N`); otherwise "not
reported". An escaped defect is a feature added with `feature.sh add "title" "criterion" --fixes F003`
for a done F003. Add `--json` for a dashboard.

**Serial resources.** Two tasks of a batch may both use a test database or an end-to-end lane, as long as
only one command at a time does:

    bash harness/bin/feature.sh serial F001 e2e-lane -- npm run e2e

It runs the command in the feature's folder, waits its turn across all features (it says so), returns
the command's exit code and is never an attempt. After `SERIAL_WAIT` seconds it gives up with exit 75.
It refuses a resource that is not in `SERIAL_RESOURCES`, and a feature that is parked or not in
progress. When a scout reports a shared name that is in neither setting, `batch.sh check` keeps the two
tasks apart and says which setting to use.

**Models.** `feature.sh model <id> <role>` prints the model and effort for each helper. With the
default ladder:

| Helper | Rung |
|---|---|
| scout, documenter | 1; 2 for a second run |
| implementer | low or medium risk 2, high 4; plus one per REJECT or step-up |
| reviewer, `test-reviewer`, other added roles | At least 3 and never below the implementer, but at most 4 while the task is not high risk; high risk: at least 4. A role's own `model:` stays a floor |
| `security-reviewer`, `db-reviewer` | Never below 4, whatever the risk |
| arbiter | `ARBITER_MODEL`; effort `ARBITER_EFFORT`, else high (opus), and xhigh once the feature has a REJECT or step-up |

With your own `MODEL_LADDER` the starting rungs follow the models in it, not these numbers. The leader
passes the result when it starts the helper; no script can check that it did.

**Decisions.** `DECIDE="advisor"` keeps the user out of technical choices: `ask` needs one of the
kinds reserved for the user (security, data, money, compliance, permissions, business,
irreversible); a technical question goes to the arbiter; a task at its attempt limit steps up a
model rung instead of waiting, until the top rung. A task with its own worktree that comes to
wait on the user is **parked**: it is pending again and holds no seat, fence or risk rule, its
worktree and records stay, and `feature.sh start <id>` resumes it after the answer (checked like
any start against the tasks running then). `feature.sh park <id> "why"` parks a task by hand.

## X. Profiles: guardrails for one kind of product (1.5.0)

A profile is a small set of files in `package/profiles/<name>/` that the installer adds to a project
on request. One ships: **`saas-multitenant`**, for a system that serves several customer
organisations from one installation. It adds:

- `harness/roles/security-reviewer.md`: a read-only reviewer for **every** feature
  (`required: always`). In a new project a high-risk feature has a report of its own, the low- and
  medium-risk tasks of a batch share one, and a change of only documents and styles needs none
  (section W, "Lean reviews"); `SECURITY_REVIEW_MODE="every_task"` gives every feature its own;
- `harness/docs/saas-multitenant.md`: the guardrails as a checklist (tenant separation, sign-in and
  two-factor, permissions, money, audit trail, secrets);
- a row for each in `roles/index.md` and `docs/index.md`;
- in `config.sh`: `PROFILE`, and its list of risky paths in `HIGH_RISK`, only when that is empty. A
  `HIGH_RISK` of your own is kept, and the installer prints the profile's list as a note.

**Add it** (new or existing project), from the main harness, or ask the AI there: "Add the
saas-multitenant profile to <project>":

    bash bin/install.sh <project> --profile saas-multitenant --dry-run
    bash bin/install.sh <project> --profile saas-multitenant --yes

An unknown name is refused, with the list of those available. For several projects at once:
`install-all <folder> --only "A,B" --profile saas-multitenant`. Finish a feature in progress first: it
would also need the new reviewer's PASS, and a row for the new document may have to wait for the next
upgrade. Work on the paths in `HIGH_RISK` runs on a stronger model and only beside low-risk work, so
you may shorten the list if it catches too much. Do not remove sensitive paths: the list also decides
which features get a security report of their own. Then, in the project, rerun
`bash harness/bin/role.sh subagent --all` (Claude Code), go through the checklist with the AI and commit.

**Upgrades.** Later installs need no `--profile`: they read `PROFILE` and keep the profile's files up to
date by the rules of section E. A file you changed, or had before, is kept and listed: if you already
had a `security-reviewer`, compare the two, because only `required: always` in its front matter makes
it required without being named.

**Remove it.** In the project: set `PROFILE=""` in `harness/config.sh` first (or the next upgrade puts the
files back), then delete `harness/roles/security-reviewer.md`, `harness/docs/saas-multitenant.md`, their
rows in `roles/index.md` and `docs/index.md`, and `.claude/agents/security-reviewer.md` if it exists.
Clear `HIGH_RISK` if you do not want the profile's list; if you keep it, `doctor.sh` warns that high-risk
work has no security reviewer. Run `bash harness/bin/doctor.sh`, then commit.

**Write another one.** Copy `package/profiles/saas-multitenant/` to a new name and edit:

| File | Holds |
|---|---|
| `profile.sh` | Two plain assignments: `PROFILE_DESC="one line"` and `PROFILE_HIGH_RISK="patterns"` |
| `harness/` | The files to add, laid out as in a project: `roles/<name>.md`, `docs/<name>.md` |
| `rows/roles-index.md`, `rows/docs-index.md` | A markdown table (header, separator, one row per file) with the same columns as `package/harness/roles/index.md` and `docs/index.md` |

The folder name may hold letters, digits and `-`. Do not reuse the name of a file the package already ships. Keep it free of product and company names.
Try it on a throwaway project first, with `--dry-run`: a second real run must say "Nothing to change".

## Y. Set up or upgrade a Main Orchestrator

A Main Orchestrator is a main harness folder of its own: the menu, the scripts, the package and an own
memory (`brain/`). One serves all the projects of one person. Set up another for a separate group of
projects, another team, or a folder on another computer.

    bash bin/install-main.sh C:/Apps/Harness --dry-run     # the plan; changes nothing
    bash bin/install-main.sh C:/Apps/Harness --yes         # set up, or upgrade the one that is there
    .\hm.cmd install-main C:\Apps\Harness --dry-run        # the same from PowerShell or cmd

Or type `/harness` and pick "Install or upgrade the harness, or set up a Main Orchestrator", then
"Set up or upgrade a Main Orchestrator".

**Which folder.** A folder of its own next to the projects, such as `C:\Apps\Harness` beside
`C:\Apps\ProjectA`. The folder may be new; the folder above it must exist.

| The folder | What `install-main` does |
|---|---|
| New or empty | Sets it up |
| Already a Main Orchestrator | Upgrades it; refuses when that one is newer |
| Directly contains projects (a sub-folder with `.git`, a harness, or a `package.json`, `go.mod` or similar) | Refuses and recommends `<folder>/Harness`. `--allow-projects` installs there anyway: Claude Code then loads its `AGENTS.md` and `CLAUDE.md` into every project below |
| Has a Main Orchestrator in a sub-folder | Refuses and names that one (same override) |
| Is a project, or has its own `AGENTS.md`, `bin/` files or others with the same names | Refuses; there is no override |

**What it writes.**

| Part | New | Upgrade |
|---|---|---|
| `bin/`, `package/`, `.claude/`, `hm.cmd`, `AGENTS.md`, `CLAUDE.md`, `INSTALL.md`, `.gitignore`, `.gitattributes` | Copied. Local settings (`*.local.json`), worktrees and `*.tmp` files are left out | Missing files are added and changed ones replaced. Each replaced file is first saved in `.upgrade-backup/<old version>-<time>/` (not saved in git) |
| `brain/` | Created empty. The source's projects, lessons, catalog and skills are never copied | Never touched |
| Files you added, such as a role in `package/harness/roles/` | | Kept and listed. A row you added to a file that was replaced (`package/harness/roles/index.md`) is in the backup: copy it back |

It never commits, and changes nothing in the source or in any project. Projects keep reporting to the
main harness that installed them; to move one, run `install <project>` from the new one.
`scan`, `install-all` and `install` recognise a Main Orchestrator and leave it alone.
To upgrade, run `install-main` from the newer copy and name the older one.
