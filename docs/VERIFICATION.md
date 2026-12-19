# Harness verification

Status: design draft, 2026-12-11. Nothing in this document has been built or executed.

This document describes how the harness checks work: which checks exist, when each runs, what counts as evidence, and how to tell whether the harness itself is worth having. The exact contract of the verify command (inputs, exit codes, output format, checks) is in `SPECIFICATION.md` section 11; hooks are in section 8. This file does not redefine them.

## 1. Reading rules

Labels are the same as in the rest of the set: **(S)** a sourced documentation claim with its link, none of it executed; **(D)** a design decision; `UNVERIFIED` a point the research could not confirm. `Q` numbers are the research report's open questions; `T` numbers are the executed tests in `OPEN-QUESTIONS.md`.

Two terms used here: a **gate** is a point where work is stopped until a check passes; **evidence** is the output of a command that anyone can run again.

## 2. The layered model

Five layers, from fastest and weakest to slowest and strongest. Each layer runs the same underlying checks or a superset; no layer has rules of its own (D).

| Layer | What runs | When | Who triggers it | Can it be skipped by the agent? | Authority |
|---|---|---|---|---|---|
| 1. Hook-time fast checks | `hook stop` runs `verify --fast`; `hook pre-tool-use` checks one path. | At the end of a turn; before an edit (Claude Code). | The tool, if hooks are installed and trusted. | It does not run at all without hooks or trust. | Lowest. Feedback only. |
| 2. Verify command | `verify --fast` during work; `verify --full` before any completion claim. | On demand. | The agent, following the `core` block and `hx-verify`; the human. | Yes. An instruction is advisory. | Evidence for claims. |
| 3. End-to-end checks | The project's own `e2e` command, if any, as a full-tier command; otherwise a manual walk through the acceptance statements. | Before marking a feature verified. | The agent or the human. | Yes. | Evidence that the feature works for a user. |
| 4. Independent review | `hx-review` in a fresh context: a new session, a subagent, or a human. | When a change is ready. | The human, or the agent on request. | Yes. | Judgement on what tests cannot see. |
| 5. CI | `verify --full` on the pushed commit, where the project has CI; otherwise the human running it before merge. | On push or before merge. | The CI system or the human. | No. | Final. |

Sourced basis for the ladder: (S) enforcement runs from a line in the prompt, to a condition checked after every turn, to a `Stop` hook that "sends Claude back to work if the script exits with code 2", to review by "a fresh subagent that hasn't seen your conversation", with CI, branch protection and a person who approves the merge as the last line, [Claude Code best practices](https://code.claude.com/docs/en/best-practices). (S) Tool hooks are "a useful guardrail, not a complete enforcement boundary", [Codex hooks](https://learn.chatgpt.com/docs/hooks). The five-layer arrangement and the rule that all layers call one command are (D).

Why one command behind every layer (D): a rule that exists only in a hook is not checked when the hook does not fire; a rule that exists only in CI is discovered late. Putting every rule in `verify` means the agent, the hook, the human and CI see the same result.

## 3. Evidence before claims

Rules for agents (D, built on the sourced statements below):

1. Never say work is done, fixed or passing without having run the check in the same session, after the last change.
2. A claim carries its evidence: the command that was run and the `VERIFY` summary line it printed, for example `VERIFY full pass checks=9 failed=0 warn=1 skip=1 duration=94s run=V-20261211T161200Z-a81c`.
3. If a check was not run, say so and say why. "Not run" is an acceptable report; an unsupported "passes" is not.
4. Skipped and `baseline-red` checks are named in the report, not folded into "pass".
5. A feature is called verified only after `feature set <id> verified` succeeded.
6. Reading the code and concluding it is correct is not evidence.

Sourced basis: (S) "Give Claude something it can run that comes back pass or fail", and "Claude stops when the work looks done", [Claude Code best practices](https://code.claude.com/docs/en/best-practices). (S) "Evidence before claims, always", [Superpowers verification skill](https://github.com/obra/superpowers/blob/main/skills/verification-before-completion/SKILL.md). (S) Agents asked to grade their own work skew positive, [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps).

What evidence exists where:

| Evidence | Location | Committed | Written by |
|---|---|---|---|
| Summary and logs of each run | `.harness/local/verify/<run_id>/` | no | CLI |
| `verify.run` event | `.harness/local/events/YYYY-MM-DD.jsonl` | no | CLI |
| Feature stamp | `verified` in `.harness/state/features.json` | yes | CLI |
| Session record | `Verify:` line in `.harness/state/progress/history.md` | yes | agent or CLI |

The committed stamps are records, not proof. The proof is reproducibility: check out the commit and run `verify --full` (D).

## 4. Layer 1: hook-time fast checks

Installed only on request, for Codex and Claude Code (`SPECIFICATION.md` section 8).

- The stop gate runs the fast tier only. The fast tier is the built-in state and budget checks plus the project commands the profile marks `fast`, with a total budget of 120 seconds (D).
- The fast tier should hold lint and type checks, not the test suite, unless the suite runs in seconds. (S) A fast default option that runs a sample of tests is the published pattern for agent-facing test harnesses, [Building a C compiler](https://www.anthropic.com/engineering/building-c-compiler).
- A hook failure of its own (missing profile, timeout, unreadable input) never blocks. It exits 0 and logs `hook.error`. This is fail-open by design (D): a broken harness must not trap a session.
- A verify result of `error` (exit code 3) does not block either.
- The gate does nothing in an untrusted project, because the tool does not run the hook. (S) [Codex hooks](https://learn.chatgpt.com/docs/hooks).

Fail-open against fail-closed, per hook (D):

| Hook | On check failure | On hook error | Reason |
|---|---|---|---|
| `session-start` | not applicable | open | A missing digest is an inconvenience. |
| `pre-tool-use` | closed (exit 2) | open | The same rule is enforced by `guard.protected` later. |
| `stop` | closed (exit 2), up to the cap | open | A stuck gate is worse than a missed one; layer 5 still applies. |

## 5. Layer 2: the verify command

Summary only; the contract is `SPECIFICATION.md` section 11.

- One entry point: `node .harness/bin/harness.mjs verify`, with `--fast` (default) and `--full`.
- It runs built-in checks on harness state and the project's own commands from `.harness/profile.json`. It knows nothing about any language; the profile supplies the commands.
- Exit code 0 means no check failed, 1 means at least one failed, 3 means verify could not run. It never returns 2.
- Output is short and line-oriented: one `PASS`, `WARN` or `ERROR` line per check, a `fix:` remediation on every `WARN` and `ERROR` line, and a final `VERIFY` summary line. Full command output goes to a log file. (S) "The test harness should not print thousands of useless bytes", and failures should put `ERROR` and the reason on one line, [Building a C compiler](https://www.anthropic.com/engineering/building-c-compiler).
- A project with no confirmed commands still gets the built-in checks; verify passes with warnings and says the profile is incomplete (D).

What verify does not do (D): it does not install dependencies, start services, fix anything, or call a model. It does not judge code quality.

## 6. Layer 3: end-to-end checks

(S) Unit tests and API calls passed while features did not work end to end; testing "as a human user would", with browser automation, caught failures that were not visible from the code alone, [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents).

Design (D):

1. If the project has an end-to-end command, it is a profile command with ID `e2e` and tier `full`. It then runs inside `verify --full` and therefore inside `feature set <id> verified`.
2. If the project has none, the agent walks through each acceptance statement of the feature by actually exercising the behaviour (running the program, calling the endpoint, opening the page) and records what it did in the plan's `Validation and Acceptance` section. This is weaker evidence and the plan says so.
3. The harness ships no browser automation, no test framework and no MCP server. Which end-to-end tool a project uses is the project's choice.
4. Acceptance statements are written so they can be exercised: an observable behaviour, not an implementation detail.

## 7. Layer 4: independent review

(S) Review in "a fresh subagent that hasn't seen your conversation", [Claude Code best practices](https://code.claude.com/docs/en/best-practices). (S) A separate evaluator, tuned to be sceptical, catches problems that a generator grading itself lets through, at a real cost in time and money, [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps).

Design (D):

1. `hx-review` describes a review, not a reviewer. It can be run by the same tool in a new session, by a subagent where the tool has them, by a different tool, or by a human reading its checklist.
2. The reviewer starts from the diff, the plan and the feature's acceptance statements, not from the author's summary.
3. It reports only correctness and requirement gaps: behaviour that does not meet an acceptance statement, a missing test for new behaviour, a weakened check, a broken convention that `verify` does not catch. Style preferences are out of scope.
4. Each finding names the file and line, what is wrong and how it was established. Findings are fixed or answered in the plan's `Decision Log`.
5. Review is optional per change. The harness ships no reviewer subagent definition and no mandatory review gate (cut for proportion; P9 in `ARCHITECTURE.md`).

When to use it (D): changes to interfaces, data handling, security-relevant code, or anything the full lane was chosen for.

## 8. Layer 5: CI as final authority

(S) Tests, type checks and CI are the deterministic side of the ladder, with "Branch protection, a person who approves the merge" holding the line at the end, [Claude Code best practices](https://code.claude.com/docs/en/best-practices).

Design (D):

1. The final gate is `verify --full` run by something the agent does not control: CI on the pushed commit, or the human before merging.
2. CI runs `node .harness/bin/harness.mjs verify --full --base <merge base>` so that protected-change checks compare against the branch point, not only the last commit.
3. The harness does not create CI files (decision D-24). `.harness/README.md` gives the command to add. Node.js must be available in the CI job.
4. For a solo project without CI, the equivalent is the human running the same command in their own terminal before merging or releasing. The harness makes that one command.
5. A local Git pre-commit or pre-push hook that runs `verify --fast` is a reasonable addition a project makes itself; the harness does not install it.

## 9. Doctor: checking the installation

`node .harness/bin/harness.mjs doctor` checks that the harness is installed correctly and that nothing has drifted. It reads only and writes nothing, not even an event, so it is safe to run from a parent-folder scan. Exit code 0 means no failure, 1 means at least one failure, 3 means it could not run. (S) A separate validation command beside the installer is common in the prior art, [codex-harness README](https://github.com/revfactory/codex-harness/blob/main/README.md), [AI-DLC workflows](https://github.com/awslabs/aidlc-workflows). The check list is (D).

| ID | Check | Result if not met |
|---|---|---|
| DR-01 | Node.js meets the minimum version. | fail |
| DR-02 | `.harness/manifest.json` exists and validates against its schema. | fail |
| DR-03 | The version in `.harness/VERSION`, the manifest and `registry.json` agree. | fail |
| DR-04 | Every `owned` file in the manifest exists and its hash matches. | fail (missing), warn (modified) |
| DR-05 | Every `seeded` file in the manifest exists. | warn |
| DR-06 | Every managed block has exactly one begin and one end marker, and its body hash matches the manifest. | fail (markers), warn (body modified) |
| DR-07 | Every file with merged keys parses as JSON and still contains the recorded values. | fail (does not parse), warn (value missing or changed) |
| DR-08 | Each skill folder name equals its `name`; front matter has only `name` and `description`; the description is quoted and within 1024 characters. | fail |
| DR-09 | With `adapter-claude`: every file under `.claude/skills/hx-*` is byte-identical to its source under `.agents/skills/hx-*`. | fail |
| DR-10 | With `adapter-claude`: `CLAUDE.md` exists, is not a symlink, and contains the `@AGENTS.md` import. | fail |
| DR-11 | Root `AGENTS.md` exists and contains the `core` block. No `AGENTS.override.md` exists in the project root. | fail |
| DR-12 | No `CLAUDE.md`, `.claude/CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md` or `GEMINI.md` exists in an ancestor directory. | warn, with the path |
| DR-13 | Every state file validates against its schema; front matter of `current.md`, plans and managed documents is valid. | fail |
| DR-14 | `.harness/local/` is ignored by Git and no file under it is tracked. | fail |
| DR-15 | No symlink or junction exists among the installed paths. | fail |
| DR-16 | No path recorded in any harness file is absolute or leaves the project root. | fail |
| DR-17 | `AGENTS.md` is within the size budget (with the baseline ratchet). `current.md` is within its limit. | as in `verify` |
| DR-18 | The profile has at least one confirmed command with tier `fast` or `full`. | warn: `profile incomplete` |
| DR-19 | The project is a Git repository. | warn |
| DR-20 | With a hooks component: the hook entries present in the settings file equal the recorded ones; `.codex/config.toml` has no inline `[hooks]` table beside `.codex/hooks.json`. | warn |
| DR-21 | Open human steps in `registry.json`. | warn, listing each |
| DR-25 | `hooks-codex` is enabled and the project is not a Git repository. | fail |
| DR-22 | Harness-owned text files have LF line endings. | warn |
| DR-23 | `features.json` has more than 300 entries. | warn |
| DR-24 | A `.codex/skills/` folder exists (legacy location, `UNVERIFIED`, Q3). | warn |

What doctor cannot check (D), and what the human does instead:

| Cannot check | Human check |
|---|---|
| Whether the tool actually loaded the instructions. | (S) In Codex: `codex --ask-for-approval never "Summarize the current instructions."`, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). (S) In Claude Code: `/status`, [Claude Code memory](https://code.claude.com/docs/en/memory). |
| Whether the project is trusted. | Start the tool in the project and look for the trust prompt or status. |
| Whether hooks are trusted and fire. | (S) `/hooks` in Codex and in Claude Code, [Codex hooks](https://learn.chatgpt.com/docs/hooks), [Claude Code hooks](https://code.claude.com/docs/en/hooks). Then end a turn and look for the status message. |
| Whether skills are listed. | (S) `/skills` in Codex, [Codex skills](https://learn.chatgpt.com/docs/build-skills). |

`SOP-06-post-install-verification.md` walks through both tables.

## 10. Completion gates per tool

What can stop an agent from ending its turn with failing checks, per tool. All tool behaviour is as documented, not observed.

| Tool | Advisory gate (always) | Mechanical gate (opt-in) | Tool-native options the human may add | Limits |
|---|---|---|---|---|
| OpenAI Codex | The `core` block and `hx-verify`. | `Stop` hook calling `hook stop`; exit 2 creates a continuation prompt from the reason. (S) [Codex hooks](https://learn.chatgpt.com/docs/hooks) | `codex exec` in a script for unattended checks. (S) [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) | Needs a trusted project and a reviewed hook. Shell on Windows, other exit codes and any cap on continuations are `UNVERIFIED` (Q6). |
| Claude Code | The `core` block (through the `CLAUDE.md` import) and `hx-verify`. | `Stop` hook calling `hook stop`; `PreToolUse` guard. (S) [Claude Code hooks](https://code.claude.com/docs/en/hooks) | `/goal <condition>`; `/code-review`. (S) [Claude Code best practices](https://code.claude.com/docs/en/best-practices) | The tool overrides a blocking `Stop` hook after eight consecutive blocks. Non-interactive sessions run committed hooks without a trust dialog. (S) [Claude Code hooks](https://code.claude.com/docs/en/hooks) |
| Antigravity CLI | The `core` block and `hx-verify`. | None shipped. A `Stop` event exists, but exit-code semantics and trust are `UNVERIFIED` (Q7). (S) [Antigravity hooks](https://antigravity.google/docs/hooks/) | - | Advisory only in version 1. |
| Gemini CLI (legacy) | The `core` block (through `context.fileName`) and `hx-verify`. | None shipped. An `AfterAgent` event exists. (S) [Gemini CLI hooks reference](https://geminicli.com/docs/hooks/reference/) | - | Advisory only in version 1. |

For every tool the real gate is layer 5.

## 11. Loop guards

A gate that sends the agent back to work can loop: the agent cannot fix the failure, the gate blocks again, and tokens burn. Guards (D unless marked):

1. **Block cap.** `hook stop` blocks at most `policy.stop_gate.max_consecutive_blocks` times in a row per session (default 3), then lets the turn end and logs `gate.released`. The count is kept in `.harness/local/gate.json`, not taken from the tool. (S) Claude Code has its own cap of eight; both tools pass `stop_hook_active` to tell a hook it is already in a continuation, [Claude Code hooks](https://code.claude.com/docs/en/hooks), [Codex hooks](https://learn.chatgpt.com/docs/hooks).
2. **A stated way out.** Every block message ends with the alternative: record the failure as a blocker in `current.md` and stop. An agent that cannot fix a failure is told to stop and report, not to try harder.
3. **Time budget.** The fast tier stops starting commands after 120 seconds. Each hook entry has an explicit timeout (150 seconds for `Stop`), far below the 600-second default of both tools.
4. **Environment errors never block.** Exit code 3 from verify and any internal hook error release the gate.
5. **No retries inside verify.** A flaky command fails once and is reported; verify does not re-run it. If a project command is flaky, the human moves it to tier `full` or `off`.
6. **Same failure, same message.** The block reason is the first failing check's `ERROR` line with its remediation, so the agent gets a specific next step instead of a general instruction to continue. (S) "keep going, don't be lazy" is "more likely to cause over-work than fix a stall. Giving Claude a check to pass is different, and still worth doing", [Claude Code best practices](https://code.claude.com/docs/en/best-practices).
7. **Advisory and off modes.** A project where the gate does more harm than good sets `policy.stop_gate.mode` to `advisory` or `off`. That is a profile policy change and so a protected change a human accepts.
8. **Visible afterwards.** `gate.blocked` and `gate.released` events let the human see how often the gate fired and whether releases by cap are common, which is the signal to fix the check or the gate.

## 12. Brownfield baseline capture

An existing project may already have failing tests or lint errors. The harness must neither hide them nor make every session start red. The mechanism is the baseline (`SPECIFICATION.md` section 11.5). No primary source describes this for agent harnesses; it is (D) and needs a prototype (decision D-17).

Procedure, as run by the installer (see `SOP-01-install-existing-project.md`):

1. The human confirms the project's commands in the profile. Unconfirmed commands are not run.
2. Before any file is written, the installer runs each confirmed command once and records exit code, duration and, where a `count_regex` is set, the failure count. This is the "before" record.
3. After the install is applied, it runs them again. Any difference in exit code or count is a stop condition: the install changed the project's behaviour.
4. The result is written to `.harness/state/baseline.json`. Commands that failed are marked `known_failing`.

Behaviour afterwards:

- A known-failing command that still fails is reported as `baseline-red` and does not fail verify or block the stop gate.
- If a count is tracked and rises, verify fails: the agent made it worse.
- The first time the command passes, the mark is removed for good. From then on a failure is a failure.
- The baseline never loosens without a human's `accept`.
- `status` shows the number of known-failing commands at every session start, so the debt stays visible.

Limits to state plainly (D): without a `count_regex` the baseline knows only pass or fail per command, so a suite that was failing can gain new failures unnoticed. Projects that are red at install should set a count pattern or split the failing part into its own command. Capturing the baseline runs the project's commands, which may be slow or have side effects; the human decides which commands are safe to run.

The same ratchet idea covers two non-command measures: an `AGENTS.md` already over the size limit, and the number of documents without front matter.

## 13. Evaluating whether the harness helps

The harness costs context, time and attention. Whether it pays for itself in a given project is an empirical question that the research does not settle: (S) one controlled study found that context files did not generally improve task success and raised cost by more than 20 percent, [arXiv 2602.11988](https://arxiv.org/abs/2602.11988); (S) another found lower runtime and fewer output tokens with an `AGENTS.md` present, [arXiv 2601.20404](https://arxiv.org/abs/2601.20404). The first study's figures differ between versions of the paper and were flagged as internally inconsistent (Q17), so neither number is used as a target here.

### 13.1 Method

Sourced basis: (S) start with "20-50 simple tasks drawn from real failures"; grade "what the agent produced, not the path it took"; prefer code-based graders; run several trials, because a task that passes 75 percent of the time passes three times in a row only about 42 percent of the time, [Demystifying evals](https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents).

Design, scaled down for a solo developer (D):

1. **Task set.** Collect real tasks from the project's own history: a bug that was fixed, a small feature that was added. For each, keep the starting commit, the request as it was given, and a check that decides success (usually the tests that were added with the real fix). Ten tasks are a useful start; the sourced guidance of 20 to 50 is the target for the package's own test suite.
2. **Conditions.** Run each task with the harness installed and with it uninstalled, same tool, same model, same request.
3. **Trials.** At least three per task and condition. Report the pass rate, not a single run.
4. **Grading.** By the check, not by reading the transcript. Record also wall time and, where the tool reports it, token use. (S) `codex exec --json` emits machine-readable events for scripted runs, [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode).
5. **Decision rule.** Keep the harness, or a component, if it raises the pass rate or lowers rework at a cost the developer accepts. If it changes nothing measurable, remove it.

### 13.2 Ablation per component

(S) "every component in a harness encodes an assumption about what the model can't do on its own, and those assumptions are worth stress testing", [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps).

Each component in `.harness/state/registry.json` states its assumption. The ablation test for a component is the same task set run with that component disabled (`component disable <id>`):

| Component | Assumption to test | Signal that it can go |
|---|---|---|
| `hooks-codex`, `hooks-claude` | Without a stop gate the agent ends turns with failing fast checks. | With hooks disabled, sessions still end with a passing fast verify as often as before. `gate.blocked` events were rare to begin with. |
| `adapter-claude` skill copies | Claude Code does not read `.agents/skills/`. | Test T3 shows it does. |
| `adapter-claude` import stub | Claude Code does not read `AGENTS.md` reliably without it. | The project needs only versions where native reading works and no `CLAUDE.md` exists. |
| `core`: start and end skills | The agent does not orient itself or leave state without being told how. | Sessions without the skills leave `current.md` and the plan equally current. |
| `core`: stamp and protected-change checks | The agent sometimes marks work done without evidence or weakens a check. | No `state.features` or `guard.protected` finding over a long period. |

### 13.3 Cheap signals from normal use

Without running any evaluation, the events log and Git history answer some questions (D):

- How often did the stop gate block, and how often was it released by the cap? Many cap releases mean a check the agent cannot satisfy.
- How often did `verify.run` go from fail to pass within a session? That is the gate doing useful work.
- How many `hook.error` events? Any steady number means a broken hook.
- How many `change.accepted` events? A rising number means the protected set is too wide or the requirements are unstable.
- How often does a human still find a failure after the agent reported success? This is not in any log; the human notes it in the plan's `Surprises & Discoveries`. It is the number that matters most.

Events are local and expire after 30 days by default, so these are observations for the developer, not a metrics system. The harness has no telemetry and sends nothing anywhere.

### 13.4 Acceptance of the package itself

Before any of this, the package has to work as specified. The testable acceptance criteria are in `SPECIFICATION.md` section 15, and the first build milestone is the executed install test matrix described in `OPEN-QUESTIONS.md`.
