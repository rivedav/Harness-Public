# Harness conventions

Status: design draft, 2026-12-11. Nothing in this document has been built or executed.

These are the working rules the harness asks agents and humans to follow in a project. The installed file `.harness/guide/conventions.md` is a short form of this document (under 150 lines); this file is its design source and gives the evidence. Formats and paths are defined in `SPECIFICATION.md`; this file does not redefine them.

Labels are the same as in the rest of the set: **(S)** a sourced documentation claim with its link, none of it executed; **(D)** a design decision; `UNVERIFIED` a point the research could not confirm.

## 1. How conventions are enforced

A convention is placed on the highest rung it can reach (D, after R17 of the research report):

| Rung | Mechanism | Reliability | Used for |
|---|---|---|---|
| 1 | A check in `verify`: a built-in check, or the project's own lint, type check or test. | Holds whenever verify runs. | Anything that must not be violated. |
| 2 | An opt-in hook or permission rule. | Holds only in a trusted project, in the tool that has the hook, for the tool calls the hook covers. | Faster feedback for a rule that is already on rung 1. |
| 3 | A sentence in `AGENTS.md`, a skill or a conventions file. | Advisory. | Preferences, and rules no program can check. |

Sourced basis: (S) rules encoded as custom linters with remediation text in the failure message, and "enforce boundaries centrally, allow autonomy locally", [Harness engineering](https://openai.com/index/harness-engineering/). (S) Codex describes hooks as "a useful guardrail, not a complete enforcement boundary", [Codex hooks](https://learn.chatgpt.com/docs/hooks).

Keep the enforced set small (D). Each new check costs run time on every verify and a maintenance burden; add one when the same mistake has happened twice, not in advance. (S) "add rules only after repeated mistakes" is the published Codex advice for instruction files, [Codex best practices](https://learn.chatgpt.com/guides/best-practices); applying it to checks is (D).

## 2. Writing instruction files

These rules apply to the root `AGENTS.md` and to any nested `AGENTS.md` a project adds.

| # | Rule | Evidence |
|---|---|---|
| I1 | Keep the root file near 100 lines and never above 200. | (S) "roughly 100 lines", [Harness engineering](https://openai.com/index/harness-engineering/). (S) "target under 200 lines per CLAUDE.md file", [Claude Code memory](https://code.claude.com/docs/en/memory). Enforced by `budget.agents-md`. |
| I2 | Write only what an agent could not work out from the code: exact commands, conventions that differ from the ecosystem default, hard constraints, and pointers. | (S) The file "works best when it only holds what Claude couldn't work out from the code itself", [Claude Code best practices](https://code.claude.com/docs/en/best-practices). |
| I3 | Do not describe the architecture or list the directory tree in the instruction file. Link to a document. | (S) Describing architecture in `CLAUDE.md` is on the vendor's list of advice to stop following, [Claude Code best practices](https://code.claude.com/docs/en/best-practices). (S) Repository overviews in context files did not help in one controlled study, [arXiv 2602.11988](https://arxiv.org/abs/2602.11988); see the caveat in `OPEN-QUESTIONS.md` Q17. |
| I4 | Point, do not paste. One line with a path beats a copied section. | (S) `AGENTS.md` as a table of contents into `docs/`, [Harness engineering](https://openai.com/index/harness-engineering/). |
| I5 | No emphasis by capitals, no "IMPORTANT", no "do not be lazy" or "think hard" phrasing. If a line is ignored, shorten the file or turn the line into a check. | (S) All of these are listed as retired advice for current models, and "adding IMPORTANT probably won't fix it", [Claude Code best practices](https://code.claude.com/docs/en/best-practices). The source covers Claude models only; applying it to other tools is (D). |
| I6 | Give the reason with a rule when it is not obvious, in one clause. | (D). No fetched source was recorded for this rule. |
| I7 | Write commands exactly as they are run, in a code span, with the working directory if it is not the project root. | (S) Build and test commands are among the sections the open format suggests, [agents.md](https://agents.md/). |
| I8 | Add a line only after a mistake has happened and been understood; remove lines that no longer earn their place. | (S) "add rules only after repeated mistakes" and ask for a retrospective after a repeated mistake, [Codex best practices](https://learn.chatgpt.com/guides/best-practices). |
| I9 | Never create `AGENTS.override.md` for harness purposes, and never edit inside the `HARNESS` markers. | (S) An override file replaces `AGENTS.md` in its directory for Codex, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). |
| I10 | Tool-specific instructions go below the import line in `CLAUDE.md` (Claude Code) and nowhere else. Do not copy `AGENTS.md` content into them. | (S) `@AGENTS.md` import with Claude-specific lines below it is the documented pattern, [Claude Code memory](https://code.claude.com/docs/en/memory). |
| I11 | A nested `AGENTS.md` in a subdirectory is allowed for rules that apply only there. Keep it under 50 lines. It counts toward Codex's combined 32 KiB limit. | (S) One file per directory from root to working directory, concatenated, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). The 50-line figure is (D). |

Secondary evidence, not used as a basis for any limit: an industry blog estimates that current models follow about 150 to 200 instructions consistently, [Writing a good CLAUDE.md](https://www.humanlayer.dev/blog/writing-a-good-claude-md); a vendor study describes recall falling as context grows, [Context rot](https://www.trychroma.com/research/context-rot).

## 3. Docs as code and the index

1. **Documents live in the repository, under `docs/`,** and change in the same commit as the code they describe. (S) The repository's `docs/` directory as the system of record, [Harness engineering](https://openai.com/index/harness-engineering/).
2. **A new document starts from `.harness/templates/doc.md`** and has front matter with at least `title`, `type` and `status` (`SPECIFICATION.md` section 12.8). An existing document gets front matter when it is next edited in substance, not in a bulk pass (D).
3. **One document, one type.** Choose from `architecture`, `conventions`, `decision`, `explanation`, `how-to`, `reference`, `spec`, `tutorial`. (S) The last four separate four different reader needs, [Diátaxis](https://diataxis.fr/).
4. **Rebuild the index in the same change.** After adding, moving, renaming or retitling a document, run `node .harness/bin/harness.mjs docs index`. `verify --full` fails if the committed index differs from the tree.
5. **Never edit `.harness/state/docs-index.json` by hand.** It is generated.
6. **Review dates are claims.** Set `last_reviewed` only when the document was actually re-read against the code. A stale date produces a warning after `policy.docs_freshness_days`, not a failure (D).
7. **Link documents to documents; name code, do not link it.** (S) Name important files, modules and types without linking them, because links go stale, [ARCHITECTURE.md essay](https://matklad.github.io/2021/02/06/ARCHITECTURE.md.html).
8. **Supersede, do not delete.** A replaced document gets `status: superseded` and `superseded_by`. Delete only when nothing links to it.
9. **Decisions that outlive the current task get a decision record** in `docs/decisions/`, numbered, from `.harness/templates/decision.md`. (S) [MADR](https://adr.github.io/madr/). Decisions inside one piece of work go in the plan's `Decision Log`.
10. **A root `ARCHITECTURE.md` is optional.** If the project has one, keep it short, describe only what is stable, and revisit it rarely. (S) The essay advises revisiting such a document a couple of times a year instead of keeping it in step with the code, [ARCHITECTURE.md essay](https://matklad.github.io/2021/02/06/ARCHITECTURE.md.html).

Cut (D): an `llms.txt` file, a generated Markdown site map, and automatic "doc-gardening" agents. (S) Scheduled doc-gardening is described in [Harness engineering](https://openai.com/index/harness-engineering/); for a solo project the freshness warning is enough.

## 4. Plans, progress and features

### 4.1 Plans

1. Any change that needs more than one step gets a plan in `docs/exec-plans/active/`, created with `plan new`. A one-step, one-file change needs none.
2. Use the quick lane unless the work spans several sessions, changes an interface, or carries risk a reviewer would want written down; then use the full lane (D).
3. A plan is self-contained: someone with only the plan and the repository can continue. (S) "Every ExecPlan must be fully self-contained", [codex_exec_plans.md](https://raw.githubusercontent.com/openai/openai-cookbook/HEAD/articles/codex_exec_plans.md).
4. Update `Progress` at every stopping point with a UTC timestamp, for example `- [x] (2026-12-11 16:10Z) Reset endpoint returns 410 for expired links`. Checklists appear only in `Progress`. (S) same source.
5. Record a surprise when it happens, in `Surprises & Discoveries`, with the evidence. Record each decision in `Decision Log` with its reason.
6. When the work is done, fill `Outcomes & Retrospective` and run `plan complete <id>`. Never copy a finished plan into another document; it moves as it is.
7. Never keep two plans for the same work. If the approach changes, rewrite the plan and note the change in its `Decision Log`.

### 4.2 Progress

1. `.harness/state/progress/current.md` is rewritten, not appended. It holds the present position only and stays within 100 lines. (S) "It's a DIGEST, not an archive", [GSD state template](https://raw.githubusercontent.com/gsd-build/get-shit-done/HEAD/get-shit-done/templates/state.md).
2. `next_action` must be something the next session can do without asking or reading anything else.
3. Update `current.md` when the position changes: a plan step completes, a blocker appears, the active feature changes. Not only at session end, because a session can end without warning. (S) "ASSUME INTERRUPTION", [Memory tool](https://platform.claude.com/docs/en/agents-and-tools/tool-use/memory-tool).
4. `history.md` is append-only. Add one entry per session with `session end`. Never edit or remove an earlier entry.
5. The hand-off note `.harness/local/handoff.md` is for the same machine and the next session only. Nothing may exist only there.
6. One active plan and one active feature at a time. (S) Working on one feature per session is the published routine, [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents).

### 4.3 Features

1. Add a feature with `feature add` before starting work on it, with at least one acceptance statement a human can check.
2. Change status only with `feature set`, which refuses a transition the specification does not allow. Never edit `.harness/state/features.json` by hand.
3. A feature is `implemented` when the code is written and `verified` only when `feature set <id> verified` succeeded, which runs the full verify.
4. Never delete a feature or rewrite its acceptance statements to match what was built. If the requirement changed, a human accepts the change (`accept`) and a decision record says why. (S) "YOU CAN ONLY MODIFY ONE FIELD", [coding_prompt.md](https://raw.githubusercontent.com/anthropics/claude-quickstarts/HEAD/autonomous-coding/prompts/coding_prompt.md).
5. In an existing project, add features only for what is being changed. Do not back-fill the registry with everything the project already does.

## 5. Commits

1. Commit at every point where `verify` passes and a unit of work is complete. Small commits are the undo mechanism. (S) Git as the state-tracking and recovery mechanism, [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents).
2. State changes travel with the code they describe: the plan's `Progress`, `features.json`, `current.md` and the code change go in the same commit (D).
3. Commit subjects use (S) [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/): `<type>[optional scope]: <description>`, where `fix` and `feat` are the two types the standard defines. If the project already has a different commit convention, the project's convention wins and is written in `docs/conventions.md` (D).
4. Harness maintenance uses the scope `harness`: `chore(harness): install 0.1.0`, `chore(harness): upgrade to 0.2.0`. An install or upgrade is its own commit with nothing else in it, so it can be reverted alone (D).
5. Reference the feature ID in the body when a commit advances a feature: `Refs: F-7k2q`.
6. Never commit anything under `.harness/local/`, and never commit secrets or `.env` files.
7. End a session with a clean working tree or with the reason it is not clean written in `current.md`. (S) Leave the codebase in a clean state at the end of each session, [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents).
8. An agent does not run destructive Git commands (`reset --hard`, `clean`, forced push, history rewriting, branch deletion) without the human confirming the exact command (D).

## 6. Definition of done

A unit of work is done when all of these hold (D, assembled from the sourced rules cited in `VERIFICATION.md`):

1. Its acceptance statements are met, and the agent can say how each was checked.
2. `node .harness/bin/harness.mjs verify --full` exits 0, and the agent has quoted the command and its `VERIFY` summary line.
3. No check was weakened to get there (section 7).
4. Tests exist for new behaviour where the project has a test command. If none could be written, the plan says why.
5. The plan's `Progress` is complete and, if the plan is finished, it has been completed with `plan complete`.
6. The feature status is `verified`, set through the CLI.
7. Documents that describe the changed behaviour are updated and the docs index is rebuilt.
8. `current.md` shows the new position and next action; a history entry exists for the session.
9. The work is committed.

If any item cannot be met, the work is not done. The agent says which item is open and records it as a blocker; it does not describe the work as complete. (S) "Evidence before claims, always", [Superpowers verification skill](https://github.com/obra/superpowers/blob/main/skills/verification-before-completion/SKILL.md).

When the project has no confirmed full-tier command, items 2 and 6 cannot be met mechanically. The agent then states exactly what it ran by hand and leaves the feature at `implemented` (D).

## 7. Anti-weakening and protected state

An agent under pressure to make a check pass can change the check instead of the work. These changes are protected: they need a human's acceptance through `accept`, and `verify` fails without it.

| Protected | What counts as a change | Checked by |
|---|---|---|
| Feature definitions | Any change to an existing feature's `id`, `title`, `acceptance`, `priority`, `spec` or `depends_on`; removing a feature; removing an item from `tests`. | `state.features` |
| Evidence stamps | Writing `verified` by hand. | `state.features` |
| Baseline | Setting `known_failing` back to true, raising a `count` or a budget, removing an accepted change, re-capturing. | `guard.protected` |
| Profile | Changing `commands`, `test_globs` or `policy`. | `guard.protected` |
| Harness-owned files | Any edit under `.harness/bin/`, `.harness/schemas/`, `.harness/guide/`, `.harness/templates/`, the skills, or inside a managed block. | `guard.protected`, `doctor` |
| Manifest | Any hand edit of `.harness/manifest.json`. | `doctor` |
| Project paths in `protected_paths` | Any edit. The project lists its own, for example CI workflow files or lint configuration. | `guard.protected` |

Also against the rules, and only partly detectable in version 1 (D; `OPEN-QUESTIONS.md` T10):

- deleting a test, or marking it skipped, to make a run pass (deletion is reported as a warning by `guard.tests`);
- lowering a coverage or lint threshold;
- adding an ignore comment or a broad exception handler to silence a failure;
- replacing an assertion with a weaker one.

The rule for an agent: if a check fails and the agent believes the check is wrong, it stops, says so with the evidence, and asks. It does not edit the check. (S) "The assistant must not rewrite protected settings to pass its own check", [claude-code-harness README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md). Mechanical detection of weakened tests has no primary source; it is (D).

The acceptance path exists because some protected changes are legitimate: a requirement is dropped, a test runner is replaced. `accept` records who decided nothing, only that a decision was made, with a reason and optionally a decision record; the review of `baseline.json` in the commit is the control.

## 8. Naming

| Thing | Rule | Example |
|---|---|---|
| Harness directory | `.harness/` | |
| Skills | `hx-` plus lowercase words joined by hyphens; folder name equals `name` | `hx-verify` |
| Managed block IDs | lowercase letters, digits, hyphens | `core` |
| Feature IDs | `F-` plus 4 to 8 lowercase letters or digits, allocated by the CLI | `F-7k2q` |
| Plan files | `YYYY-MM-DD-<slug>.md`, slug lowercase with hyphens; the ID is the name without `.md` | `2026-12-09-password-reset.md` |
| Decision records | `NNNN-title-with-dashes.md`, four digits, next free number | `0003-switch-test-runner.md` |
| Verify run IDs | `V-` plus UTC time plus four random characters, allocated by the CLI | `V-20261211T101500Z-k3p9` |
| Event names | `<noun>.<verb or state>`, from the closed list in `SPECIFICATION.md` section 12.4 | `verify.run` |
| Check IDs | `<group>.<name>` for built-in checks; the profile command ID for project commands | `state.schema`, `lint` |
| Profile command IDs | conventional names, with `:<part>` for a multi-part project | `test`, `test:api` |
| Component IDs | `core`, `adapter-<tool>`, `hooks-<tool>` | `hooks-codex` |
| Timestamps | UTC, ISO 8601, seconds, `Z` suffix; dates as `YYYY-MM-DD` | `2026-12-11T16:13:05Z` |
| Paths in any harness file | relative to the project root, forward slashes, no `..` | `docs/decisions/0003-switch-test-runner.md` |
| Files and folders the harness creates | lowercase, hyphens, no spaces | |

Names that must not be used (D): `AGENTS.override.md`; any skill name without the `hx-` prefix for a harness skill; the Claude Code reserved skill folder `synced` ((S) [Claude Code skills](https://code.claude.com/docs/en/skills)); persona or product names taken from other kits (see the licence cautions in `REFERENCES.md`).

## 9. Adding project conventions without editing harness files

Harness-owned files are replaced on upgrade, so project rules never go in them. The extension points are (D):

| To add | Put it in | Loaded how |
|---|---|---|
| A rule every session must know | Root `AGENTS.md`, outside the `HARNESS` block | By every tool at start |
| Longer project conventions | `docs/conventions.md` | The `core` block points to it; agents read it when relevant |
| A rule for one subdirectory | A nested `AGENTS.md` there | By Codex and Antigravity when working in that directory; by Claude Code only through a nested `CLAUDE.md` that imports it |
| A project procedure | A skill in `.agents/skills/<name>/` with a name that does not start with `hx-` (and a copy in `.claude/skills/` if Claude Code is used) | By each tool's skill discovery |
| A project check | A command in `.harness/profile.json` `commands`, tier `fast` or `full`, confirmed by a human | Run by `verify` |
| A path agents must not edit | `.harness/profile.json` `protected_paths` | Checked by `guard.protected` |
| A different location for plans, decisions or docs | `.harness/profile.json` `paths` | Used by the CLI and rendered into the `core` block at the next upgrade |
| A stricter or looser limit | `.harness/profile.json` `policy` | Used by `verify` and the stop gate |
| A Claude-only instruction | `CLAUDE.md`, below the import line | By Claude Code |
| A project hook | The project's own entries in `.codex/hooks.json` or `.claude/settings.json`, beside the harness entries | By the tool; the harness records and touches only its own entries |

Precedence when two rules conflict (D): a human's instruction in the conversation, then the root `AGENTS.md` outside the block, then `docs/conventions.md`, then `.harness/guide/conventions.md`. A check in `verify` is not overridden by prose at any level; it is changed through the profile and `accept`.

What a project must not do: edit files under `.harness/bin/`, `.harness/schemas/`, `.harness/guide/` or `.harness/templates/`, edit a harness skill, or edit inside a managed block. `doctor` reports such edits and `upgrade` stops on them. To change harness behaviour, change the profile, or change the package and upgrade.
