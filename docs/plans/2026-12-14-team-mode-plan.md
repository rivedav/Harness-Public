# Team mode (harness 1.4.0) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a project's leader run read-only scouts, plan a batch of non-colliding features, build them in parallel worktrees on cheap-first models, and merge and document them, with every rule a script can check checked by a script.

**Architecture:** Shell only. `lib.sh` gains settings, test slots, a re-entrant lock and the model ladder; a new `teamlib.sh` holds path matching, scout and plan parsing, claims and risk; a new `batch.sh` runs the batch cycle; `feature.sh` gains parking, step-ups and the batch gates. Roles and docs carry the rules an AI follows.

**Tech Stack:** bash 3 compatible (Git Bash, macOS, Linux), git worktrees, awk/sed (POSIX).

**Spec:** `docs/specs/2026-12-14-team-mode-design.md`

## Global Constraints

- Shell only; bash 3 compatible; no GNU-only options; no `grep -iF`; strip `\r` from every file read.
- `PARALLEL=1` behaves exactly as 1.3.0 (fixture sections 1 and 2 stay green unchanged).
- No existing gate is bypassed: review, docs, roles, lessons, loop limits, fast-forward only.
- Upgrades never touch `config.sh`, `features.json`, `progress/`, `memory/`; new rules go in roles, the AGENTS block and scripts, because seeded `docs/*` are not refreshed while a feature is in progress.
- New settings get a default in `lib.sh` (an older `config.sh` must keep working) and a commented line in the package `config.sh`.
- Tests run with `HX_NO_HEARTBEAT=1` on throwaway fixtures; never push; commit by path.
- Team mode = `PARALLEL` above 1. A solo feature in team mode runs in the main folder (the 1.3.0 `PARALLEL=1` way, no worktree setup) unless started with `--worktree`; batch tasks run in worktrees. (builder's call: a worktree costs a package install and a cold build cache, which would make small tasks slower than today.)

## Review Focus

- Scout reports and `batch.md` saved with CRLF or with markdown decoration (`**Risk:** high`, `` - `src/a.txt` ``, `./src/a.txt`): parsed the same as plain text. Test in Task 2.
- A project path with a space (`C:/Apps/My Projects/ExampleApp`): every team command works. Tasks 5–7 run on a fixture named `team app`.
- A new, untracked file outside the fence: `done` refuses it like a changed one. Test in Task 6.
- The user answers a parked task while its batch is still open: it resumes inside that batch. Test in Task 4/6.
- A test slot left by a killed run (dead pid) does not block later runs. Test in Task 1.

---

### Task 1: lib.sh foundations (settings, test slots, lock, ladder, stubs)

**Files:** Modify `package/harness/bin/lib.sh`, `package/harness/hooks/stop_until_green.sh`, `package/harness/.gitignore`; Test: `tests/team-mode.sh` section 4.

**Interfaces — Produces:**
- Defaults: `AGENTS_AT_ONCE=5 TESTS_AT_ONCE=1 TEST_WAIT=1800 SHARED="" HIGH_RISK="" MODEL_LADDER="haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh" DECIDE="user" DOC_PATHS="*.md docs/"`.
- `ROLES_CORE=" leader implementer reviewer arbiter scout documenter "`.
- `state_lock` returns at once when `progress/.lock/pid` is `$$`.
- `run_tests [dir]`: with `PARALLEL` > 1 takes a slot `progress/.testslot.<n>` (n ≤ `TESTS_AT_ONCE`, pid inside, dead or pid-less-after-5s slots taken over), waits up to `${HX_SLOT_WAIT:-$TEST_WAIT}` s, else prints `harness: no free test slot` to stderr and exits 75 without running. `NO_SLOT_MSG="harness: no free test slot"` is the marker callers test for.
- `ladder_size`, `ladder_rung <n>` → `"<model> <effort>"` (n capped to 1..size).
- `stub_model/stub_effort`: `scout` → rung 1, `documenter` → rung 2. `stub_tools`: `access: writes-docs` → `Read, Grep, Glob, Edit, Write, Bash`.
- `parked_file <id>` = `progress/parked_<id>`; `is_parked <id>`.

- [ ] Step 1: add section 4 tests: old `config.sh` without new keys loads (`feature.sh list` ok; `bash -c '. lib.sh; echo $MODEL_LADDER'` prints the default); `ladder_rung 0`→`haiku medium`, `3`→`sonnet high`, `9`→`opus xhigh`; with `PARALLEL=2 TESTS_AT_ONCE=1`, a `slow.flag` test run in the background holds the slot and a second run with `HX_SLOT_WAIT=0` prints `no free test slot` and counts no attempt; a `.testslot.1` holding a dead pid is taken over.
- [ ] Step 2: run `bash tests/team-mode.sh <scratch>`: section 4 fails.
- [ ] Step 3: implement; stop hook calls `HX_SLOT_WAIT=0 run_tests` and allows the stop on the marker; `.gitignore` adds `progress/.testslot.*` and `progress/.batch_done`.
- [ ] Step 4: run: sections 1–4 pass.
- [ ] Step 5: commit.

### Task 2: teamlib.sh (paths, scout and plan parsing, claims, risk, rungs)

**Files:** Create `package/harness/bin/teamlib.sh` (sourced after `lib.sh`); Test: section 5 (unit checks through `bash -c '. lib.sh; . teamlib.sh; ...'`).

**Interfaces — Produces:**
- Paths: `BATCH=progress/batch.md`, `BATCHREC=progress/.batch` (`<B-id> <plan cksum> <base sha> <epoch> <F,ids,at,first,check>`), `BATCHDONE=progress/.batch_done`; `team_on` (PARALLEL > 1).
- `norm_path <p>`: strip `\r`, backticks, surrounding spaces, leading `./`; `\` → `/`.
- `covers <entry> <path>`: entry ending `/` = folder prefix; entry with `*?[` = shell `case` pattern; else equal. `overlaps <a> <b>`: globs reduce to their folder before the first wildcard (`""` = everything); folder/folder prefix either way; folder/file prefix; file/file equal.
- `scout_file <id>`; `scout_field <id> <Key>` (tolerates `**Key:**`, CRLF); `scout_list <id> <Key>` (items under `Touches:`/`Docs:`).
- `batch_plan_id`, `batch_tasks` (ids of `## F…` sections before `## Later`), `plan_field <id> <Key>`, `plan_list <id> Fence`, `batch_open_id`, `batch_rec <field-no>`, `batch_lists <id>`, `batch_unchanged`, `batch_checksum`.
- `task_claims <id> [plan|scout]` → one claim per line: `p:<path>` (fence or scout Touches, plus Shared items with `/` or `.`, plus each `SHARED` path an entry overlaps) and `t:<token>`. `claims_clash <idA> <idB> <mode>` → prints the first clash (`src/a/ <-> src/a/x.ts`, or token), exit 0 if any.
- `last_risk_record <id>` (last `risk` score event, all time), `effective_risk <id>` → `low|medium|high` (max of scout, plan `Risk:`, record; `high` when a claim path overlaps a `HIGH_RISK` path; `medium` when none).
- `stepups_since_start <id>` (`reject` + `stepup` events since the last `start`), `rung_for <id> <role>`: scout 1 (2 when a report exists), documenter 2, implementer `low 2 | medium 3 | high 4` + step-ups, reviewer `max(implementer, 3)`, added role `max(reviewer, first rung whose model = role's model:)`, capped; `model_line <id> <role>` → `model=<m> effort=<e> rung=<n>/<N> (<why>)`; arbiter → `ARBITER_MODEL/EFFORT`.
- `branch_files <id>`: files changed on `harness/<id>` since its merge-base with the start branch (worktree commits included, nothing when no branch).

- [ ] Step 1: section 5 tests: `covers src/ src/a.txt`=yes, `covers src/a.txt src/ab.txt`=no, `covers 'apps/*.ts' apps/x/y.ts`=yes; `overlaps src/ src/a/b`=yes, `overlaps src/a src/b`=no, `overlaps '*.md' x/y`=yes; CRLF + bold scout report parses Risk `high`, Touches `src/a.txt`, `src/b/`; plan with backticked `./src\c.txt` fence entry → `src/c.txt`; `effective_risk` = max (scout low + record high → high; none → medium; HIGH_RISK `src/auth/` + Touches `src/auth/x` → high); rung table values and the cap.
- [ ] Step 2: run: fails (no teamlib.sh).
- [ ] Step 3: implement.
- [ ] Step 4: run: sections 1–5 pass.
- [ ] Step 5: commit.

### Task 3: feature.sh models, step-ups and advisor questions

**Files:** Modify `package/harness/bin/feature.sh`; Test: section 6.

**Interfaces — Consumes:** Task 2 `rung_for`, `model_line`, `effective_risk`, `ladder_size`. **Produces:** commands `model <id> <role>`, `risk <id> low|medium|high "why"` (score `risk`, any status but done), `stepup <id> "why"` (score `stepup`, in progress), `test <id>` (tests in `feature_dir`, slot, no attempt, no lock); `ask <id> [<kind>] "question" [layer]` where a reserved kind (`security data money compliance permissions business irreversible`) is written as `Kind:` in the question file, and with `DECIDE=advisor` a missing or unreserved kind is refused, naming `feature.sh arbitrate <id> technical "..."`; `record_attempt` with `DECIDE=advisor` and rung below the top: `score stepup … auto` + `score resume`, prints `STEP UP`, no question; at the top rung it escalates as 1.3.0.

- [ ] Step 1: section 6 tests: rungs for low/medium/high implementer (2/3/4 → `sonnet medium`, `sonnet high`, `opus high`); `stepup` and a REJECT each add one; reviewer never below 3; `test` runs and a red `test` adds no attempt; `DECIDE=advisor`: `ask F001 "q"` refused with `arbitrate`, `ask F001 business "q"` waits, Kind recorded; three same failures → `STEP UP` and no question, repeated until the top rung, then a question.
- [ ] Step 2: run: fails. Step 3: implement (lock list: add `test|model` to the no-lock commands). Step 4: run: sections 1–6 pass. Step 5: commit.

### Task 4: parking

**Files:** Modify `package/harness/bin/feature.sh`; Test: section 7 (fixture `team app`, `PARALLEL=2`).

**Interfaces — Produces:** `park_feature <id> <why>` (takes the lock, in progress + `has_wt` only: status `pending`, `parked_<id>` = `<epoch> <why>`, score `park`; keeps worktree, branch, `start_<id>`, `current_<id>.md`, reports, records); `ask_user` calls it when `has_wt`; command `park <id> "why"`; `start <id>` on a parked feature resumes (seat and batch rules apply; re-adds the worktree from `harness/<id>` without `-b` if gone, then `WORKTREE_SETUP`; status `in_progress`; `rm parked`; score `resume`; prints `sync` hint); `rollback` accepts a parked feature; `finish_state` removes `parked_<id>`; `check/docs/review/done/sync` refusals on a parked feature say `parked … resume: feature.sh start <id>`; `list` marks `[PARKED]`.

- [ ] Step 1: section 7 tests: worktree feature + `ask` → status pending, `[PARKED]`, a third feature can start in its seat; check refused with the resume hint; answer → start resumes, APPROVE recorded before the park still counts (`done` after sync needs no new review), attempts reset; escalation from `check` parks and leaves no `.lock`; explicit `park`; `rollback` of a parked feature keeps the branch; `PARALLEL=1` `ask` does not park and `park` is refused.
- [ ] Step 2: run: fails. Step 3: implement. Step 4: run: sections 1–7 pass. Step 5: commit.

### Task 5: batch.sh status, scouts, plan, check

**Files:** Create `package/harness/bin/batch.sh`; Test: section 8.

**Interfaces — Consumes:** teamlib. **Produces:**
- `batch.sh` (status: settings, open batch and its tasks, parked, ready tasks with scout risk, one next step), `batch.sh scouts [id ...]` (ready tasks without a report, up to `AGENTS_AT_ONCE`; with ids: those, re-scout rung), `batch.sh plan` (spec 5.3 rule; writes `progress/batch.md` with `# Batch B00n`, per task `## F… — title`, `Risk:`, `Fence:` list (scout Touches + `branch_files`), `Shared:`, `Brief:` placeholder `(TODO: the leader writes …)`, then `## Later` with reasons; refuses while a batch is open; one task → no file, "start it solo"), `batch.sh check` (spec 5.3 refusals, all listed at once; active = in progress, or pending and not parked; records `BATCHREC`, score `batch_check`).
- [ ] Step 1: section 8 tests with hand-written scout reports: plan takes two disjoint tasks, puts an overlapping one, a high-risk one (deferred), an unscouted one, one with questions and one after an unfinished one in Later; only high ready → planned alone; one ready → "start it solo", no file; check refuses: TODO brief, fence missing a Touches path, fence `harness/docs/`, two fences overlapping, files inside one `SHARED` folder, the same Shared token, a high-risk task beside another, more than `PARALLEL`, a feature in progress outside the batch; passes and records after fixes.
- [ ] Step 2: run: fails. Step 3: implement. Step 4: run: sections 1–8 pass. Step 5: commit.

### Task 6: batch gates in feature.sh, and batch.sh close

**Files:** Modify `package/harness/bin/feature.sh`, `package/harness/bin/batch.sh`; Test: section 9.

**Interfaces — Produces:** `start` in team mode: open batch → id must be listed and the plan unchanged; no open batch → only with nothing in progress, in the main folder (`--worktree` for a worktree); `docs <id> batch "names"` (open-batch task only); `done`: fence check on `branch_files` after `wt_commit` (refusal names each file and the amend-then-check fix), high-risk refusal while another feature is in progress, touches `BATCHDONE` for a batch task; `batch.sh close` (spec 5.3 step 10): commits dirty `DOC_PATHS` files outside `STATE_PATHS` with `hx_git` as `harness: documentation pass for batch B00n`, refuses any other dirty file, archives `batch.md` and the documenter report, removes `BATCHREC` and `BATCHDONE`, score `batch_close`.

- [ ] Step 1: section 9 tests: start of an unlisted feature refused; plan edited after check → start refused; solo start uses the main folder, refused while another runs; full batch of two: build in worktrees, one changes a file outside its fence (and one leaves a new untracked file outside it) → done refused; amend fence + check → done; `docs batch` accepted only for batch tasks; high-risk task done refused while another runs; close refused while a task runs, without the documenter report, with a report older than the last done, with a deferred document unchanged (then accepted with `Unchanged: architecture — why`), with a dirty non-doc file; close commits only the doc files; next plan allowed; a parked task answered while its batch is open resumes in it.
- [ ] Step 2: run: fails. Step 3: implement. Step 4: run: sections 1–9 pass. Step 5: commit.

### Task 7: roles, config, AGENTS block, briefing, status, doctor, score, role.sh

**Files:** Create `package/harness/roles/scout.md`, `package/harness/roles/documenter.md`; Modify `roles/index.md`, `roles/leader.md`, `roles/implementer.md`, `roles/reviewer.md`, `config.sh`, `package/AGENTS.block.md`, `init.sh`, `bin/status.sh`, `bin/doctor.sh`, `bin/score.sh`, `bin/role.sh`, `README.md` (package harness), `skills/add-role/SKILL.md` if it lists reserved names; Test: section 10.

**Interfaces — Produces:** scout report form exactly as spec 5.2; documenter report `progress/documenter_<B>.md` with `Verdict:` and optional `Unchanged:` lines; leader "Team mode" section (cycle, `feature.sh model` before every helper, at most `AGENTS_AT_ONCE` helpers, start the batch's tasks at once, one merged fix list per task, advisor rule, park and report waits at the end); `status --json` gains `"team": {"on", "tests_at_once", "decide", "batch": null|{"id","checked","tasks"}, "parked": []}`; briefing shows team line, open batch, parked tasks, registers `scout documenter` sub-agents; doctor validates `MODEL_LADDER`, `DECIDE`, numbers, and warns "in progress without its worktree" only when `current_<id>.md` exists; score table gains `STEPUPS` and `BATCHES`; `role.sh add` reserves `scout documenter`.

- [ ] Step 1: section 10 tests: fresh install has both roles and index rows; `doctor.sh` clean; `role.sh subagent --all` writes `scout` (`model: haiku`, `effort: medium`, read-only tools) and `documenter` (`model: sonnet`, docs tools); `status.sh --json` parses (node, else PowerShell, else skipped) and has `team`; briefing shows the batch and parked lines; bad `MODEL_LADDER` → doctor problem; score shows the new columns.
- [ ] Step 2: run: fails. Step 3: implement. Step 4: run: sections 1–10 pass. Step 5: commit.

### Task 8: upgrade from 1.3.0, main harness docs, version

**Files:** Modify `INSTALL.md` ("Upgrade to 1.4.0", section W → team mode, U), `docs/LEAN-DESIGN.md` (§5 rows, §6 results, §7 UNVERIFIED, §8 limits), `README.md`, `.claude/skills/harness/SKILL.md` ("Turn on team mode"), `AGENTS.md` (table row), `docs/ARCHITECTURE.md` and `docs/SPECIFICATION.md` where they describe parallel features, `package/harness/VERSION` → `1.4.0` last; Test: section 11.

- [ ] Step 1: section 11 tests: a 1.3.0 package (`tests/fixtures/harness-1.3.0`) installs an ExampleApp-shaped fixture (feature in progress in the main folder, `security-reviewer` added, dirty state); the 1.4.0 dry run lists the new scripts and roles and changes nothing; the upgrade keeps the feature in progress and the added role; a second run says "Nothing to change"; with `PARALLEL=3` set afterwards the main-folder feature still checks and finishes, and `batch.sh check` refused while it runs.
- [ ] Step 2: run: fails until VERSION and docs land. Step 3: implement. Step 4: full run passes. Step 5: commit; independent review of the whole diff (fresh Opus reviewer), fix, re-run, commit; advisor before declaring done.
