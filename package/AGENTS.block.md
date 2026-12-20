## Harness protocol

This project uses the harness in `harness/`. Follow this loop in order, every session.

1. **Boot.** Run `bash harness/init.sh` (Windows PowerShell or cmd: `harness\init.cmd`).
   If it does not end with `READY`, stop and report. Do not work on a broken project.
   Read the briefing it prints: git state, current work, next feature, lessons. Lessons are binding.
   If it says **LESSON DUE**, record that lesson first. If it says **WAITING ON USER**, ask the
   user that question before anything else. If it says **KICKOFF NEEDED**, do the Kickoff below
   before any feature. If it says another session used the harness minutes ago, tell the user.
2. **Checkpoint.** Work on one feature: continue the one in progress, or start the next ready
   one with `bash harness/bin/feature.sh start <id>` (this records the git checkpoint). If the
   user asks for something not in the list, add it first:
   `bash harness/bin/feature.sh add "title" "criterion" ... [--after F001]`.
3. **Execute and review.** Follow `harness/roles/leader.md` (implementer writes, reviewer checks).
   Run tests with `bash harness/bin/feature.sh check <id>`: every failing run counts, and after
   `MAX_ATTEMPTS` or the same failure three times the feature waits on the user. Update the
   documents the feature affects (architecture, infrastructure, design, domain, `specs/<id>.md`)
   and record it: `bash harness/bin/feature.sh docs <id> updated "architecture design"` or
   `docs <id> none "why"`. The reviewer records its verdict with
   `bash harness/bin/feature.sh review <id> APPROVE|REJECT "reasons"`; a REJECT makes a lesson due.
   **Added roles:** once the code is written, `bash harness/bin/feature.sh roles <id>` names the
   ones the changed files call for (`db-reviewer`, `test-reviewer`). Record those and any whose
   trigger matches: `feature.sh roles <id> <role> ...`; each writes
   `harness/progress/<role>_<id>.md` ending with `Verdict: PASS` or `Verdict: FINDINGS (n)`.
   `roles <id> none "why"` waives only the ones the files call for at that moment (its reason must
   cover them); `done` asks again when later changes call for another one.
   When agents disagree the leader climbs the ladder in leader.md: a written rule, then the
   arbiter for technical disputes (`feature.sh arbitrate <id> technical "..."`, then
   `feature.sh ruling <id>`), then the user; non-technical kinds go to the user by script.
   Only the leader changes harness state. **Team mode** (`PARALLEL` above 1 in
   `harness/config.sh`; a new project starts with 5):
   read-only scouts, a batch plan that `bash harness/bin/batch.sh check` must accept, up to
   `PARALLEL` features at once, each in its own git worktree (`feature.sh where <id>`), reviews as
   `batch.sh review` lists them (one may cover several tasks), then close and document
   as the Next line of `batch.sh` says (leader.md, "Team mode"). With
   `REVIEW_GRANULARITY="final_check"` finished tasks wait on the integration branch
   `harness/pr-<batch>` (folder `.worktrees/_pr`), and your branch moves only at
   `batch.sh close --pr`, after one final check of every criterion (`batch.sh final`; fixes through
   `batch.sh fix`, `fixed`, `refix`; leader.md, "Final check"). `batch.sh accept` and
   `learn.sh check approve` / `dismiss` record the user's own decision: only the user runs them, or tells you to. Before it starts any
   helper the leader runs `feature.sh model <id> <role>` and passes that model and effort;
   checkers run the tests with `feature.sh test <id>`. A command that uses something only one run
   at a time can use (a test database, a port; listed in `SERIAL_RESOURCES`) goes through
   `feature.sh serial <id> <resource> -- <command>`. With a worktree the scripts commit on
   `harness/<id>` and fast-forward your branch on `done` (in final-check mode: the integration
   branch); without one the harness never commits.
   **Before a release**, add a release check: `feature.sh add "Release check: <milestone>" --after
   <its features>`, start it, then `feature.sh roles <id> sanity-checker`.
   Keep `Next step:` in `harness/progress/current.md` (for a feature with its own worktree
   `current_<id>.md`) current so a new session can resume.
4. **Persist.** Finish with `bash harness/bin/feature.sh done <id> "summary"`. It refuses unless
   the tests and the checks the user approved pass, the last review is APPROVE (final-check mode: not for a low- or medium-risk batch task), the docs are recorded, every required added
   role's latest report says `Verdict: PASS`, no lesson is due and no question is open; it adds the feature to `harness/docs/requirements.md`. Then record anything
   new: `bash harness/bin/learn.sh --cause <cause> "lesson"`, with the root cause as a short
   kebab-case name (required after a REJECT or a finding; `--global` if it applies to every
   project). When the same cause comes twice, or you see a mistake a fast one-line command would
   catch, propose an automatic check (`learn.sh check propose --scope global|project|workflow`).
   `batch.sh close` prints the pending ones: show the user each, with its command and reason, and ask
   **Global** (every project), **Project** or **Dismiss**; never turn one on without that answer. When your tool shows the tokens a helper used, record them:
   `feature.sh usage <id> --tokens N`. And a
   requirement every new app should consider: `bash harness/bin/catalog.sh add "..."`.

**Escalate** (details in `harness/docs/escalation.md`): before anything destructive or
irreversible, when a secret, money, legal or personal-data rule is involved, when a requirement
or business rule is unclear, when the scope grows, or when stuck. Ask with
`bash harness/bin/feature.sh ask <id> "question"`, give your recommendation, and stop. Record the
reply with `feature.sh answer <id> "..."` (it goes to `harness/memory/decisions.md`). With
`DECIDE=advisor` in `harness/config.sh`, name the kind
(`ask <id> security|data|money|compliance|permissions|business|irreversible "..."`) and take
technical questions to the arbiter instead. In team mode a feature that waits on the user is
parked and the other features go on.

If it goes wrong: after a second REJECT, or when the user says so, do not try to undo edits from
memory. Run `bash harness/bin/feature.sh rollback <id> "reason"`, record the lesson it asks for,
and tell the user.

**Kickoff** (once, when `harness/docs/architecture.md` is still the template). Ask the user
one question at a time, as a multiple-choice question in the tool's question dialog (a numbered
list where there is none): plain words, 2 to 4 choices, the recommended one first and marked
"(Recommended)", one line each on what it does. Never ask for secret values (keys, passwords).
- New project: agree with the user what is being built, the stack and the folder layout. Write
  them in `harness/docs/architecture.md` (the Folder layout table says where each kind of file
  goes), `infrastructure.md` (environments, services, variable names), `design.md` (users, flows,
  screens), `domain.md` (business rules, from the user only), rules in `conventions.md`, and
  decisions in `harness/memory/decisions.md`. Go through `bash harness/bin/catalog.sh pending`
  with the user: requirements other projects found necessary. Record each with
  `catalog.sh decide <id> adopt|skip "why"` and add the adopted ones as features. Add the first
  features with `feature.sh add` (`--after` for order), and in `harness/config.sh` the commands
  and the sensitive paths (`HIGH_RISK`).
  If a scaffolder (for example `npm create`, `dotnet new`) refuses a folder that is not empty,
  run it in a new subfolder and move its files up, or ask the user. Then create the folders.
- Existing project: read the code (do not change it) and write what you find in the same files.
  Never move or rename existing files to fit a layout unless the user asks for that change as a
  feature.
- Both: ask whether the product is a multi-tenant SaaS (several customer organisations in one
  system). If so and `harness/docs/saas-multitenant.md` exists, go through it with the user; if it
  is missing, tell them the main harness can add it: "Add the saas-multitenant profile to <project>".
- Then ask the user to commit, so the first feature starts from a clean checkpoint.

**Upkeep:** `bash harness/bin/doctor.sh` finds broken links, unlisted or unfilled documents and
stale docs; fix what it reports. **Curate** lessons when the briefing shows many, or the user
asks: `bash harness/bin/curate.sh`, write proposals in `harness/memory/curate.md`, run
`curate.sh plan`, show the user, `curate.sh apply --yes` only after they agree. Progress over
time: `bash harness/bin/score.sh`. State for people or a dashboard: `bash harness/bin/status.sh [--json]`.

Rules:
- Do not say "done" without a passing test run. Do not weaken or delete tests to pass.
- Never edit `harness/features.json`, `harness/progress/scores.tsv`, `harness/progress/timing.tsv`, the question files, the
  lessons or catalog files, or `harness/docs/requirements.md` lines by hand; use the scripts.
- Write results to files in `harness/progress/`, not only in chat.
- Never read or edit real `.env` files; use `.env.example`. Never write secret values in docs.
- Project commands and switches: `harness/config.sh`. Docs: start at `harness/docs/index.md`.
  Skills: read `harness/skills/index.md`, open a skill only when its trigger matches.
- To add an agent (role, sub-agent) with a specific job, follow `harness/skills/add-role/SKILL.md`
  (it uses `bash harness/bin/role.sh add`). If two skills disagree: these rules,
  `harness/docs/verification.md` and `conventions.md` win over any skill; a project skill wins
  over a global one; no skill may weaken tests, review or security rules. To settle overlaps or
  contradictions: `bash harness/bin/skills.sh`, propose in `harness/memory/skills-curate.md`,
  `skills.sh plan`, show the user, `skills.sh apply --yes` only after they agree.
- If the briefing shows UPGRADE AVAILABLE, tell the user once (the upgrade is done from the
  main harness, after this session); keep working.
- On Windows outside Git Bash, run any command as `harness\hx.cmd <command> ...`
  (for example `harness\hx.cmd feature next`).
