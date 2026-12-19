# Open questions and unverified points

Status: design draft, 2026-12-11. Nothing in this document set has been built or executed.

This file lists what the design does not know. It has four parts: the recommended first milestone; the research report's open questions `Q1` to `Q18` with the position this design takes on each; the executed tests `T1` to `T12` that would settle them; and the design decisions that have no source at all.

Labels are the same as in the rest of the set: **(S)** a sourced documentation claim with its link, none of it executed; **(D)** a design decision; `UNVERIFIED` a point the research could not confirm on a fetched page.

## 1. Recommendation: build the test matrix first

**The first build milestone should be an executed install test matrix, before any feature work on the harness.** (D; decision D-29 in `ARCHITECTURE.md`.)

Reason: every statement about tool behaviour in this document set is a reading of documentation dated 2026-12-11. None was run. Several adapter decisions rest on points marked `UNVERIFIED`, two official pages conflict in at least four places (section 5), and the tools change quickly: (S) Codex CLI 0.177.1 was the latest release on that date, [Codex changelog](https://learn.chatgpt.com/docs/changelog). A harness built on unexecuted claims can fail silently, which is the failure this design most wants to avoid.

The matrix:

| Dimension | Values |
|---|---|
| Scenario | existing project (clean; with existing `AGENTS.md`; with existing `CLAUDE.md`; with failing tests), empty folder (with and without `git init`), parent folder with three child repositories |
| Platform and shell | Windows 11 with PowerShell; Windows 11 with Git Bash; one POSIX system |
| Tool | OpenAI Codex; Claude Code; Antigravity CLI; legacy Gemini CLI only if that adapter is kept |
| Components | core only; core plus Claude adapter; core plus hooks |

What it must produce:

1. A pass or fail for every acceptance criterion in `SPECIFICATION.md` section 15.
2. An answer, with the tool version, for each test `T1` to `T12` below.
3. The tested-versions table for the package `README.md`.
4. A list of every place where a tool behaved differently from its documentation.

The installer and CLI need only be complete enough to run the matrix. Skills, templates and the conventions guide can follow.

Second milestone (D): the brownfield baseline prototype (`T10` and decision D-17), because it is the mechanism with the least precedent.

## 2. The report's open questions

"Position" is what this design does now. "Settle by" is what would turn the position into a fact. All positions are recommended defaults that need user confirmation.

| ID | Question | Why it matters | Position in this design | Settle by |
|---|---|---|---|---|
| Q1 | Which runtime do scripts and hooks use? | It fixes every command line in every file, and it is a requirement placed on every project. | Node.js, built-in modules only, called as `node <path>` (D-01). Minimum version not set (D-31). No source compares runtimes; the choice is a design judgement. | User decision on whether requiring Node.js is acceptable for non-Node projects. Then T1. |
| Q2 | Does Claude Code read `.agents/skills/`? `UNVERIFIED`. | If yes, the skill copies in `.claude/skills/` are unnecessary. | Assume no; ship byte-identical copies checked by `doctor` (D-06). | T3. |
| Q3 | Does `.codex/skills` still work as a legacy Codex path? `UNVERIFIED`. | An existing project may have skills there that shadow or duplicate. | Never write there. Report the folder if found (`doctor` DR-24). | T2: put a skill there and see whether `/skills` lists it. |
| Q4 | How does Codex resolve the project root for a `.git` nested in another repository, and is `project_root_markers` honoured from project config? | Decides whether a child project under a parent repository is isolated. | Do not rely on either. Stop and ask when repositories are nested (SOP-03 S2; SOP-00 S4). Never set `project_root_markers`. | T12. |
| Q5 | Which statement of Codex protected paths holds, and what must be approved to write `.codex/` and `.agents/` during an install? | Decides whether an agent can perform the install unaided and where state may live. | Assume `.codex/` and `.agents/` are read-only to the agent. Keep all mutable state in `.harness/` (D-11). The human approves writes or runs the apply command (SOP-00 S14). | T8. |
| Q6 | Codex hooks: behaviour for exit codes other than 0 and 2; which shell runs `command` on Windows; deduplication across layers; a cap on `Stop` continuations. All `UNVERIFIED`. | The stop gate and the literal hook strings depend on all four. | Exit only 0 or 2. Same string in `command` and `commandWindows`, valid in POSIX shells and PowerShell. Own block counter with a cap of 3. Install in one layer only. | T4. |
| Q7 | Antigravity: hook exit-code semantics, trust, subagent format, permission model; does `agy` read `.gemini/settings.json`? All `UNVERIFIED`. | Decides whether Antigravity can have a mechanical gate. | Ship no Antigravity hooks or rules. Antigravity uses the core in place and is advisory only (D-07). | T2 with Antigravity; then a decision whether to add a hooks component. |
| Q8 | Legacy Gemini CLI: is folder trust on by default (two official pages conflict); does `context.fileName` add to or replace `GEMINI.md`; where does the ancestor walk stop; is the adapter worth building? | The adapter is one key, but a wrong value hides the instructions. | Off by default; on request write the list `["AGENTS.md", "GEMINI.md"]`, which is right under both readings. | User decision whether to keep the adapter at all. If kept, T2 with Gemini CLI. |
| Q9 | Does Claude Code strip HTML comment markers from an `AGENTS.md` it imports or reads natively? Do Codex and Antigravity tolerate them? `UNVERIFIED`. | Markers are visible text to the model if not stripped. | Use HTML-comment markers; write the block so it reads correctly with markers visible (`SPECIFICATION.md` section 4). | T11. |
| Q10 | Which Codex plugin manifest form is current for hooks, and is plugin packaging in scope? | Plugins are an alternative distribution route. | Out of scope for version 1 (D-23, D-27). | Re-read both pages when plugin packaging is considered. |
| Q11 | What is the harness directory called, and what is committed against ignored? | Every path in the set. | `.harness/`; `state/` committed, `local/` ignored (D-02, D-11). | User confirmation. |
| Q12 | Registry granularity and ID allocation. | Merge conflicts and file count. | One `features.json`; random short IDs from the CLI; sorted by ID (D-13). | User confirmation; T2 includes a two-branch merge of `features.json`. |
| Q13 | How strict is the default stop gate, what is the escape, how is the baseline stored and changed? | A gate that is too strict loops; too loose is decoration. | Default `block`, cap 3, escape by recording a blocker; baseline in `baseline.json`, tighten-only, loosening needs `accept` (D-10, D-17). | T4 for the gate; the baseline prototype. |
| Q14 | Is the parent-folder case always multi-repository, or is monorepo mode needed? | Monorepo mode needs nested instruction files and one shared state. | Multi-repository only (D-20). A parent that is one repository gets one harness at its root or nothing. | User confirmation of how their parent folders are organised. |
| Q15 | How are existing user files handled beyond `AGENTS.md`? | Brownfield safety. | Existing `docs/`: left alone, indexed as unmanaged. Existing `.codex/hooks.json`: key-level merge. Inline `[hooks]`: do not install hooks, hand the entries to the human. Git hook managers and CI: untouched (D-24). Root `AGENTS.override.md`: stop and ask. Parent `CLAUDE.md`: report and propose `claudeMdExcludes`. | T2 fixtures for each case. |
| Q16 | What licence does the harness carry, and which borrowed templates need notices? | Legal; cannot be decided by research. | Open (D-25). Default: write every template from scratch and copy no text, so no notice is owed; choose the licence before first release. See licence cautions in `REFERENCES.md`. | The owner decides. Not legal advice. |
| Q17 | Which figures from arXiv 2602.11988 can be quoted, and how is it reconciled with arXiv 2601.20404? | The two studies point in different directions on whether context files help. | Quote only the headline direction of each, with this caveat. Build no requirement on either number (D-26). | Read both papers in full, current versions, before any public claim. |
| Q18 | What is the eval set for the harness, and which tool versions form the compatibility matrix? | Without it there is no evidence the harness helps. | Method in `VERIFICATION.md` section 13; matrix in section 1 above. No tasks are defined yet. | Build the matrix; collect ten real tasks from the user's own projects. |

## 3. Executed tests

Each test is run in the matrix and recorded with tool name, version, platform and shell.

| ID | Test | Settles | What changes if the answer is unfavourable |
|---|---|---|---|
| T1 | Run the CLI on the oldest Node.js release line still maintained. Run the built-in schema validator and a full JSON Schema 2020-12 validator on the same valid and invalid inputs and compare. | Q1, D-18, D-31 | Raise the minimum version; fix the validator or narrow the keyword subset. |
| T2 | The install test matrix of section 1, including AC-43: with hooks installed and trusted, a session shows the digest at start and is sent back once by a failing fast verify. | Q3, Q7, Q8, Q12, Q15, Q18 | Per finding. |
| T3 | In Claude Code, with a skill only in `.agents/skills/` and none in `.claude/skills/`, is the skill listed and usable? | Q2 | If yes: drop the copies and DR-09 in a later version. |
| T4 | In Codex on Windows and POSIX: does the `Stop` entry of `SPECIFICATION.md` section 8.5 run as written; which shell runs it; does editing `harness.mjs` without changing the entry require a new hook review; what happens on exit 1 and exit 3; do identical entries in user and project layers run twice; how many consecutive `Stop` blocks are allowed. | Q6, Q13 | Change `commandWindows`; change the fail-open rule; change the cap; add a warning to `doctor`. |
| T5 | For `SessionStart` in Codex and Claude Code: is `{"hookSpecificOutput": {"additionalContext": ...}}` accepted, and is the text visible to the model, including after a compaction? | `SPECIFICATION.md` section 8.3 item 4 | Change the output shape per tool inside the CLI; the hook entry does not change. |
| T6 | For `PreToolUse` in Codex: what does the payload contain for a file edit made with `apply_patch`, and can the target paths be read reliably? | Whether a Codex protected-path guard can be added | Keep Codex without the guard. |
| T7 | In Claude Code: do the `permissions.deny` rules of section 8.5, with a leading `/`, match the project's `.harness/` paths from a project settings file, on Windows and POSIX? | The Claude Code deny rules | Change the path form or drop the rules and keep the hook guard. |
| T8 | In Codex with default sandbox and approval settings, in a trusted and an untrusted project: can the agent run `install --apply`; which writes prompt; which fail. | Q5 | State in SOP-00 that the human runs the apply command themselves. |
| T9 | On Windows: do manifest hashes match after a fresh clone with `core.autocrlf` true and false; does the path-scoped `.gitattributes` block cause any diff in project files; does `merge=union` on `history.md` merge two branches cleanly; does the temp-file-then-rename write succeed when another process has the file open; do the Git commands used in the SOPs behave as written. | Hash rule 13.2(1); `.gitattributes` block; atomic write rule 12(3); SOP commands | Change the normalisation rule; drop `merge=union`; add a retry or lock. |
| T10 | Prototype the baseline on a project with failing tests: capture, session, improvement, regression. Prototype detection of skipped tests and lowered thresholds on two stacks. | D-17, `guard.tests`, Q13 | Simplify the baseline to pass or fail per command; leave test-weakening as an advisory rule. |
| T11 | With the `core` block in `AGENTS.md`: ask each tool to quote its instructions. Are the marker lines present, and does their presence change behaviour? | Q9 | Shorten the markers; no structural change expected. |
| T12 | Codex and Antigravity started in: a child repository under a parent with its own `AGENTS.md`; a child repository nested in a parent repository; a folder with no `.git`. Which instruction files load? Same for Claude Code with a parent `CLAUDE.md`. | Q4, Q14, the isolation table in `ARCHITECTURE.md` section 9.4 | Add stop conditions; document a required layout. |

## 4. Design decisions with no source

The research found no primary source for these. They are this design's own inventions and carry the most risk of being wrong. Each needs a prototype or the user's judgement.

| # | Decision | Where | Risk | How to settle |
|---|---|---|---|---|
| U1 | The reading of "harness registry" as a component registry. | `SPECIFICATION.md` 12.1; D-12 | The user may have meant the feature registry or something else. | Ask the user. |
| U2 | The brownfield baseline and its tighten-only ratchet. | `SPECIFICATION.md` 11.5 | Too coarse without counts; capture may be slow or have side effects. | T10. |
| U3 | Protected-change detection and the `accept` command. | `SPECIFICATION.md` 11.4 | The CLI cannot tell a human from an agent; the gate is only as good as the review of `baseline.json`. | Use in one real project for a month; count `change.accepted` events. |
| U4 | The evidence stamp written by `feature set <id> verified`. | `SPECIFICATION.md` 12.2 | A stamp is a record, not proof; evidence logs are not committed. | Decide whether CI re-verification is enough, or whether summaries should be committed. |
| U5 | Stop-gate numbers: cap of 3 blocks, 120-second fast budget, 150-second hook timeout. | `SPECIFICATION.md` 8.4, 11.3 | Arbitrary. | Tune from `gate.blocked` and `gate.released` events. |
| U6 | Retention and size numbers: 30 days of events, 500-line history rotation, 300-feature warning, 60-file install budget, 12-line block. | `SPECIFICATION.md` 3.3, 9.1, 12 | Arbitrary. | Adjust after use. |
| U7 | The project profile format and command discovery order. | `SPECIFICATION.md` 9 | Detection may be wrong for unusual stacks; hence nothing is run unconfirmed. | T2 fixtures across several stacks. |
| U8 | The docs index format and front-matter fields. | `SPECIFICATION.md` 12.8 | Thin precedent; may be more than a small project needs. | Ablation: does anyone read the index? |
| U9 | The restricted front-matter subset and the schema keyword subset. | `SPECIFICATION.md` 12.10, 16 | A consequence of zero dependencies; may surprise people who expect full YAML. | T1; revisit if Q1 changes. |
| U10 | Binding approval to a plan hash. | `SPECIFICATION.md` 10 | Extra friction when options change. | T2. |
| U11 | The workspace registry file. | `SPECIFICATION.md` 13.4 | May be unnecessary. | Ask the user whether they want it at all. |
| U12 | One CLI copied into every project instead of a shared install. | D-01, D-27 | Copies drift between projects; upgrades are per project. | Accepted cost of isolation; revisit if the user has many projects. |
| U13 | The skill set of six and the `hx-` prefix. | `SPECIFICATION.md` 7 | Too many or too few; prefix is a taste call. | Ablation per skill; user confirmation of the prefix. |

## 5. Source conflicts carried through

These are disagreements between official pages. The design does not resolve them; it chooses the reading that is safe under both.

| Conflict | Pages | Safe reading used |
|---|---|---|
| Whether `.git`, `.codex`, `.agents` and `.aws` are always read-only in Codex's `workspace-write` sandbox, or only in "some environments". The sandboxing page was not confirmed. | [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security), [Codex advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced), [Sandboxing](https://learn.chatgpt.com/docs/sandboxing) | Treat them as read-only to agents (Q5). |
| Whether Gemini CLI `context.fileName` adds to or replaces `GEMINI.md`. | [Gemini CLI GEMINI.md](https://geminicli.com/docs/cli/gemini-md/), [agents.md](https://agents.md/) | Write a list holding both names (Q8). |
| Whether Gemini CLI folder trust is on or off by default. | [Gemini CLI trusted folders](https://geminicli.com/docs/cli/trusted-folders/), [Gemini CLI configuration](https://geminicli.com/docs/reference/configuration/) | Tell the human to check, and to trust the project folder only (Q8). |
| The Codex plugin manifest form for hooks. | [Codex hooks](https://learn.chatgpt.com/docs/hooks), [Build plugins](https://developers.openai.com/codex/plugins/build) | No plugin packaging (Q10). |
| Wording and figures between versions of arXiv 2602.11988. | [arXiv 2602.11988](https://arxiv.org/abs/2602.11988) | Quote direction only (Q17). |
| Three published plan locations from one vendor. | [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans), [Harness engineering](https://openai.com/index/harness-engineering/), [Long-horizon tasks](https://developers.openai.com/blog/run-long-horizon-tasks-with-codex) | `docs/exec-plans/`, configurable in the profile (D-15). |

One more point to keep in mind when re-checking sources: (S) the Codex documentation moved; addresses under `developers.openai.com/codex/` redirect to `learn.chatgpt.com`, as recorded in the research report. Links in this set use the address the research fetched.

## 6. Smaller unverified points

Carried from the research notes, each marked where it is used:

- Whether tools other than Claude Code tolerate extra fields in skill front matter. The harness uses only `name` and `description`.
- The exact Claude Code command that lists skills (SOP-06 step 5).
- Whether a leading `/` in a Claude Code permission rule is project-relative in a project settings file (T7).
- Whether Codex's hook hash covers only the entry or also the script it calls (T4).
- The individual risk names in the OWASP Agentic Skills Top 10; only the list's existence is cited.
- Git behaviours taken from recall in the notes: `git rev-parse --show-toplevel`, `git diff --ignore-cr-at-eol`, executable-bit handling on NTFS, rename over an open file on Windows (T9).
- Whether Claude Code, Antigravity and Gemini CLI reload instruction files during a session. The SOPs tell the human to restart in every case.
- Schema evolution across branches: schemas forbid unknown fields, so a branch with an older CLI cannot validate state written after an upgrade until it merges the upgrade (`SPECIFICATION.md` section 14). Whether this is a nuisance in practice is untested.
- Any inspection command for loaded instructions in Antigravity and Gemini CLI. None was found; SOP-06 falls back to asking the agent.
