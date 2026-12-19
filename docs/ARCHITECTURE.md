# Harness architecture

Status: design draft, 2026-12-11. Nothing in this document has been built or executed.
As built: `docs/LEAN-DESIGN.md` (version 1.4.0). Several features at once (parallel features, team
mode): `INSTALL.md` section W and `docs/specs/2026-12-14-team-mode-design.md`.

This document explains the shape of the harness and why. `SPECIFICATION.md` holds the exact formats and rules. The two are the source of truth for names and paths; every other file in the set follows them.

## 1. Reading rules

Statements about external tools carry one of three labels, the same as in `SPECIFICATION.md`:

- **(S)** a sourced documentation claim with its link. All sources were read as documentation on 2026-12-11. None was executed against an installed agent, so every (S) statement about tool behaviour is a claim made by that tool's documentation, not an observed result.
- **(D)** a design decision of this document set.
- `UNVERIFIED` a point the research could not confirm on a fetched page. `Q1` to `Q18` are the open questions of the research report; `T1` to `T12` are the executed tests listed in `OPEN-QUESTIONS.md`.

Terms are defined once, in `SPECIFICATION.md` section 1. The most used: a **harness** is the set of files, commands and conventions that guide and check AI coding agents in one project; a **tool** is one agent product (OpenAI Codex, Claude Code, Antigravity CLI, legacy Gemini CLI); the **core** is the tool-neutral part; an **adapter** is the small tool-specific part; the **CLI** is the harness program `harness.mjs`.

## 2. Goals and non-goals

### 2.1 Goals

| # | Goal |
|---|---|
| G1 | Install into an existing working project without changing its behaviour, its dependencies or any file the installer did not announce. |
| G2 | Install into an empty folder and leave a usable starting point for a new project. |
| G3 | Install into each project under a parent folder, one independent harness per project, with nothing shared between them. |
| G4 | Work first with OpenAI Codex. Work with Claude Code and Google's agents through adapters that can be added or removed without touching the core. |
| G5 | Be independent of the project's language and tooling. Everything stack-specific lives in one profile file. |
| G6 | Work on Windows 11 (PowerShell and Git Bash) and on POSIX systems with the same commands. |
| G7 | Give an agent that starts with no memory enough on disk to continue the work, and give a human a single command that says whether the work is sound. |
| G8 | Be removable. Every file the harness writes is recorded, and uninstall restores the project. |
| G9 | Stay small: plain files, one program, no service, no database, no network. |

### 2.2 Non-goals

| # | Not a goal | Reason |
|---|---|---|
| N1 | Replacing the tools' own sandbox, approval or permission systems. | (S) Codex describes its tool hooks as "a useful guardrail, not a complete enforcement boundary", [Codex hooks](https://learn.chatgpt.com/docs/hooks). The harness guides and checks; it does not contain. |
| N2 | Orchestrating several agents, running agents unattended, or scheduling work. | Out of proportion for a solo developer's projects (D). |
| N3 | A specification-driven workflow with mandatory phases. | (S) A long-running-harness study found a solo run at 20 minutes and 9 dollars against a full harness at 6 hours and 200 dollars, and advises removing components newer models no longer need, [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps). The harness offers a quick lane and a full lane and forces neither. |
| N4 | Monorepo mode: one root harness with nested instruction files. | Cut from version 1 (D, Q14). The parent-folder case is treated as several separate repositories. |
| N5 | Plugin or marketplace packaging for any tool. | Cut from version 1 (D, Q10). (S) Two Codex pages disagree on the plugin hook manifest form, [Codex hooks](https://learn.chatgpt.com/docs/hooks) and [Build plugins](https://developers.openai.com/codex/plugins/build). |
| N6 | Managing MCP servers, subagent definitions, model choice or tool configuration. | Adapter territory that differs per tool; nothing in the core needs it (D). |
| N7 | Telemetry of any kind. | (D). One prior-art kit collects usage data by default, [OpenSpec](https://github.com/Fission-AI/OpenSpec); this one never does. |

## 3. Design principles

Each principle is followed by its basis.

| # | Principle | Basis |
|---|---|---|
| P1 | **One canonical instruction file, kept short, that points instead of explaining.** | (S) "give Codex a map, not a 1,000-page instruction manual"; an `AGENTS.md` of "roughly 100 lines" used as a table of contents, [Harness engineering](https://openai.com/index/harness-engineering/). (S) Target under 200 lines per file, [Claude Code memory](https://code.claude.com/docs/en/memory). |
| P2 | **The repository is the memory.** Anything an agent needs next session is in a committed file. | (S) The repository as "system of record", [Harness engineering](https://openai.com/index/harness-engineering/). (S) "ASSUME INTERRUPTION: Your context window might be reset at any moment", [Memory tool](https://platform.claude.com/docs/en/agents-and-tools/tool-use/memory-tool). |
| P3 | **Checks are programs, not sentences.** A rule that matters is enforced by a command that exits non-zero, and its failure message says how to fix it. | (S) Custom linters whose messages "inject remediation instructions into agent context", and "enforce boundaries centrally, allow autonomy locally", [Harness engineering](https://openai.com/index/harness-engineering/). |
| P4 | **Evidence before claims.** Completion is a passing command, not a statement. | (S) "Give Claude something it can run that comes back pass or fail", [Claude Code best practices](https://code.claude.com/docs/en/best-practices). (S) Agents grading their own work skew positive, [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps). |
| P5 | **Only two things cross tools unchanged: `AGENTS.md` and Agent Skills folders.** Everything else is an adapter. | (S) [agents.md](https://agents.md/); (S) [Agent Skills specification](https://agentskills.io/specification). Hook events, payloads, settings files and trust rules differ per tool (section 7). |
| P6 | **Hooks are an optional accelerator, never the foundation.** | (S) Hooks in an untrusted Codex project are skipped, and each new or changed hook needs review, [Codex hooks](https://learn.chatgpt.com/docs/hooks). (D) A harness that only works when hooks fire fails silently when they do not. |
| P7 | **The installer plans, shows, then writes, and records everything it wrote.** | (S) SHA-256 manifests and refusal to overwrite locally modified files, [Spec Kit upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md). (S) Marker-delimited block replacement, [Ansible blockinfile](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/blockinfile_module.html). |
| P8 | **Never touch what belongs to the user or to another tool.** No writes to user-level agent folders; no trust pre-approval; no repair of files that fail to parse. | (D), following (S) "Command hooks execute shell commands with your full user permissions", [Claude Code hooks](https://code.claude.com/docs/en/hooks): installing a hook grants code execution, so a human must do the granting. |
| P9 | **Every component states the assumption it encodes and can be removed alone.** | (S) "every component in a harness encodes an assumption about what the model can't do on its own, and those assumptions are worth stress testing", [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps). |
| P10 | **Small and proportional.** Prefer one file to two and a convention to a mechanism. | (D), from the user's requirement. (S) One controlled study found context files did not generally raise task success and raised cost by more than 20 percent, [arXiv 2602.11988](https://arxiv.org/abs/2602.11988); a second found lower runtime and output tokens with `AGENTS.md`, [arXiv 2601.20404](https://arxiv.org/abs/2601.20404). The two are not reconciled (Q17); the safe reading is that every always-loaded line has a cost. |
| P11 | **Unknown is a valid state.** A missing command or an unfinished profile produces a warning, not a failure or a guess. | (D). (S) "Do not invent standards merely to fill the constitution template", [Spec Kit existing projects](https://github.com/github/spec-kit/blob/main/docs/how-to/existing-projects.md). |

## 4. Component model

The harness has five layers. Each depends only on the layers above it in this list.

| Layer | What it is | Where it lives in a project | Tool-specific |
|---|---|---|---|
| 1. Neutral core | The `core` instruction block, six skills, the conventions guide, templates, the docs skeleton. | `AGENTS.md` (block), `.agents/skills/hx-*`, `.harness/guide/`, `.harness/templates/`, `docs/` | no |
| 2. State | Plain files that carry work across sessions: component registry, feature registry, baseline, docs index, progress, plans, decisions, events. | `.harness/state/`, `.harness/local/`, `docs/exec-plans/`, `docs/decisions/` | no |
| 3. Verification | The CLI commands `verify`, `doctor`, `baseline`, `accept`, and the schemas they check against. | `.harness/bin/`, `.harness/schemas/` | no |
| 4. Adapters | Per-tool glue: the Claude Code import stub and skill copies, the legacy Gemini CLI setting, and the opt-in hook entries for Codex and Claude Code. | `CLAUDE.md`, `.claude/skills/hx-*`, `.gemini/settings.json`, `.codex/hooks.json`, `.claude/settings.json` | yes |
| 5. Installer | The CLI commands `preflight`, `install`, `upgrade`, `uninstall`, `rollback`, `workspace`, plus the manifest. | Runs from the package; the manifest is `.harness/manifest.json` | no |

Rules that hold the layers apart (D):

1. The core never names a tool. Skills name actions and harness commands.
2. Adapters contain no logic. A hook entry is one fixed command line that calls the CLI; the stub is one import line; skill copies are byte-identical.
3. State is read and written through the CLI wherever a rule must hold (features, baseline, events). Files meant for reading and writing by agents (plans, `current.md`, history, decision records) are Markdown.
4. Verification needs no agent, no hook and no network. A human or CI can run it.
5. Removing an adapter leaves the core working. Removing the core is uninstall.

A component is the unit the human enables or disables: `core`, `adapter-claude`, `adapter-gemini-legacy`, `hooks-codex`, `hooks-claude`. Antigravity needs no component because it reads the core in place. The component registry lists the enabled ones with their assumptions (`SPECIFICATION.md` section 12.1).

## 5. Directory layouts

### 5.1 Distributable package

The package is a plain folder obtained by cloning or copying. It is not published to a package registry in version 1 (D-27).

```text
<package root>/
  README.md                 what the package is, requirements, tested tool versions
  LICENSE                   licence of the harness (not decided, Q16)
  CHANGELOG.md              Keep a Changelog format
  VERSION                   SemVer string
  MANIFEST.sha256           SHA-256 of every package file, checked by self-check
  bin/
    harness.mjs             the CLI; copied to .harness/bin/ on install
    lib/                    its modules; Node built-ins only
  payload/                  everything that is copied into a project
    harness/                becomes .harness/
      README.md
      guide/conventions.md
      templates/            exec-plan.md, exec-plan-quick.md, decision.md, doc.md
      schemas/              the twelve *.schema.json files
    skills/                 hx-*/SKILL.md, copied to .agents/skills/ and .claude/skills/
    blocks/                 bodies of the managed blocks: core, claude-import, gitignore, gitattributes
    adapters/
      claude/               CLAUDE.md stub; hook and deny entries for .claude/settings.json
      codex/                hook entries for .codex/hooks.json
      gemini-legacy/        context.fileName entry for .gemini/settings.json
    seeds/                  initial profile, state files, docs/conventions.md
  docs/                     this document set, including sops/
  tests/                    fixtures and the install test matrix (built first, see OPEN-QUESTIONS.md)
```

The package contains no dependency folder and nothing that runs on its own. An agent asked to install the harness reads `docs/sops/` and runs the CLI; it MUST treat every other package file as data, not as instructions (section 9).

### 5.2 Installed project

Legend: `[O]` owned by the harness, `[S]` seeded once then owned by the project or the CLI's state, `[B]` managed block inside a project file, `[K]` keys merged into a project file, `[L]` local and ignored by Git. `(claude)`, `(hooks-codex)` and so on mark files that exist only with that component.

```text
<project root>/
  AGENTS.md                         [B] block "core"; the rest belongs to the project
  CLAUDE.md                         [O] one line "@AGENTS.md", or [B] block "claude-import"   (claude)
  .gitignore                        [B] block "gitignore": ignores .harness/local/
  .gitattributes                    [B] block "gitattributes": LF for harness paths only
  .agents/
    skills/
      hx-session-start/SKILL.md     [O]
      hx-plan/SKILL.md              [O]
      hx-verify/SKILL.md            [O]
      hx-review/SKILL.md            [O]
      hx-docs/SKILL.md              [O]
      hx-session-end/SKILL.md       [O]
  .claude/
    skills/hx-*/SKILL.md            [O] byte-identical copies                                  (claude)
    settings.json                   [K] hooks and permissions.deny entries                     (hooks-claude)
  .codex/
    hooks.json                      [K] SessionStart and Stop entries                          (hooks-codex)
  .gemini/
    settings.json                   [K] context.fileName                                       (gemini-legacy)
  .harness/
    README.md                       [O] what this is; command list
    VERSION                         [O]
    manifest.json                   install manifest: every file, block and key written
    profile.json                    [S] project profile: stacks, commands, paths, policy
    bin/
      harness.mjs                   [O] the CLI
      lib/*.mjs                     [O]
    schemas/*.schema.json           [O] twelve schemas
    guide/conventions.md            [O] harness conventions for agents
    templates/                      [O] exec-plan.md, exec-plan-quick.md, decision.md, doc.md
    state/                          committed state
      registry.json                 [S] component registry
      features.json                 [S] feature registry
      baseline.json                 [S] verification baseline and accepted changes
      docs-index.json               [S] structured docs index (generated)
      progress/
        current.md                  [S] current working state, at most 100 lines
        history.md                  [S] session history, append-only
        archive/history-YYYY-MM.md  rotated history
    local/                          [L] never committed
      events/YYYY-MM-DD.jsonl       events log
      verify/<run_id>/              evidence of each verify run
      backups/<backup_id>/          pre-change copies in non-Git targets
      handoff.md                    transient hand-off note
      gate.json                     stop-gate counter
  docs/
    conventions.md                  [S] project conventions
    exec-plans/
      active/                       [S] one living plan per work item
      completed/                    [S] finished plans
    decisions/                      [S] decision records, NNNN-title-with-dashes.md
```

Where each thing the user named lives:

| Named component | Path |
|---|---|
| Markdown instruction files | `AGENTS.md` (canonical), `CLAUDE.md` (adapter stub) |
| Hooks | `.codex/hooks.json`, `.claude/settings.json`; logic in `.harness/bin/harness.mjs hook` |
| Skills | `.agents/skills/hx-*`, copies in `.claude/skills/hx-*` |
| Structured index | `.harness/state/docs-index.json` |
| Docs architecture | `docs/` with `exec-plans/`, `decisions/`, `conventions.md`; front matter on managed documents |
| Conventions | `.harness/guide/conventions.md` (harness), `docs/conventions.md` (project) |
| Verifications | `node .harness/bin/harness.mjs verify`, `doctor`; `.harness/state/baseline.json` |
| Harness registry | `.harness/state/registry.json` (components); `.harness/manifest.json` (files) |
| Harness plan | `docs/exec-plans/active/`, `docs/exec-plans/completed/` |
| Harness events | `.harness/local/events/YYYY-MM-DD.jsonl` |
| Progress, current working | `.harness/state/progress/current.md` |
| Progress, history | `.harness/state/progress/history.md` and `archive/` |
| Features | `.harness/state/features.json` |

Documents the harness does not create at install but indexes if present: a root `ARCHITECTURE.md`, `docs/product-specs/`, `docs/references/`. (S) These names follow the layout in [Harness engineering](https://openai.com/index/harness-engineering/). Creating them empty would add files with no content (D, P10).

### 5.3 Who owns what

Three kinds of path exist in an installed project (D):

| Kind | Meaning | Paths |
|---|---|---|
| Harness-owned | Content the harness defines and may replace on upgrade. The location is the harness's choice. | Everything under `.harness/` except `profile.json`, `state/` and `local/`. |
| Tool-mandated | The location is fixed by a tool; the harness has no choice where the file goes. The content is harness-owned or shared. | `AGENTS.md`, `CLAUDE.md`, `.agents/skills/`, `.claude/skills/`, `.codex/hooks.json`, `.claude/settings.json`, `.gemini/settings.json` |
| Shared | A project-owned file in which the harness owns only a marked region or recorded values. | `AGENTS.md` (block `core`), an existing `CLAUDE.md` (block `claude-import`), `.gitignore`, `.gitattributes`, and the three JSON settings files above (recorded keys). |

Project-owned after seeding: `.harness/profile.json`, everything under `.harness/state/` (written through the CLI), and everything under `docs/`.

The exact class of every path and the upgrade and uninstall rule per class are in `SPECIFICATION.md` section 3.

## 6. Why the state is where it is

1. **One harness directory, outside every tool directory.** (S) Codex documents `.git`, `.codex`, `.agents` and `.aws` as read-only under its default `workspace-write` sandbox, [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security); another page says "some environments keep" them read-only, [Codex advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced). The conflict is unresolved (Q5). (D) State an agent must write during normal work therefore lives in `.harness/`, where no tool is documented to restrict writes. One prior-art kit that kept backups inside `.codex/` is the cautionary case, [AI-DLC workflows](https://github.com/awslabs/aidlc-workflows).
2. **Committed against ignored.** (D) Committed: everything a second machine or a later session needs (registries, baseline, index, progress, plans, decisions). Ignored: everything machine-local or high-churn (events, verify logs, backups, hand-off note, gate counter). The cost is that raw evidence is not in Git; the committed evidence is the stamp the CLI writes into `features.json` and the `Verify:` line of each history entry, and anyone can reproduce it by running `verify --full` at that commit.
3. **Plans and decisions under `docs/`, not under `.harness/`.** (S) Plans as versioned documents in `docs/exec-plans/active` and `completed`, [Harness engineering](https://openai.com/index/harness-engineering/). (D) They are project knowledge that outlives the harness; uninstall leaves them.
4. **JSON where a rule must hold, Markdown where a person or agent writes.** (S) The feature list is JSON because the model is less likely to rewrite it inappropriately, [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents).

## 7. How each tool discovers the harness

All rows are documentation claims.

| Aspect | OpenAI Codex | Claude Code | Antigravity CLI | Gemini CLI (legacy) |
|---|---|---|---|---|
| Instruction file read | `AGENTS.md`, one file per directory from the project root down to the working directory, after the user-level file. `AGENTS.override.md` wins in its directory. (S) [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md) | `CLAUDE.md` from every ancestor directory down to the working directory. `AGENTS.md` natively only from v2.1.277 and only when no `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` exists in the working directory or above. (S) [Claude Code memory](https://code.claude.com/docs/en/memory) | `AGENTS.md`, `GEMINI.md`, `.agents/AGENTS.md` and `.agents/rules/*.md`, from the workspace folder up to the `.git` root. (S) [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/) | `GEMINI.md` by default; other names through `context.fileName`. (S) [Gemini CLI GEMINI.md](https://geminicli.com/docs/cli/gemini-md/) |
| How the harness reaches it | Directly: block in root `AGENTS.md`. | `CLAUDE.md` whose content is `@AGENTS.md`. | Directly. | `.gemini/settings.json` `context.fileName` list. |
| Size limit | 32 KiB combined by default. (S) same page | Target under 200 lines per file. (S) same page | 24,000 bytes per rule file; 20,000-token always-on budget. (S) [Antigravity rules](https://antigravity.google/docs/rules/) | Not found in the research. |
| Project root | The directory holding `.git`; with no root found, only the current directory is checked. (S) [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md) | Trust is keyed on the Git repository root; project settings have no parent-directory fallback. (S) [Claude Code settings](https://code.claude.com/docs/en/settings) | With no repository, only the workspace folder. (S) [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/) | Ancestor walk bounded by `context.memoryBoundaryMarkers`, default `[".git"]`. (S) [Gemini CLI configuration](https://geminicli.com/docs/reference/configuration/) |
| Skills read from | `.agents/skills` from the working directory up to the repository root, plus user and system folders. (S) [Codex skills](https://learn.chatgpt.com/docs/build-skills) | `.claude/skills/` and `~/.claude/skills/`. `.agents/skills/` is `UNVERIFIED` (Q2). (S) [Claude Code skills](https://code.claude.com/docs/en/skills) | `.agents/skills/`. (S) [Antigravity skills](https://antigravity.google/docs/skills/) | `.agents/skills/` preferred over `.gemini/skills/`. (S) [Gemini CLI skills](https://geminicli.com/docs/cli/skills/) |
| How the harness reaches it | Directly. | Byte-identical copies in `.claude/skills/`. | Directly. | Directly. |
| Hook configuration | `.codex/hooks.json` or inline `[hooks]`; 14 events. (S) [Codex hooks](https://learn.chatgpt.com/docs/hooks) | `.claude/settings.json` `hooks`; 35 events. (S) [Claude Code hooks](https://code.claude.com/docs/en/hooks) | `.agents/hooks.json`; 6 events; exit-code semantics and trust `UNVERIFIED` (Q7). (S) [Antigravity hooks](https://antigravity.google/docs/hooks/) | `.gemini/settings.json`; 11 events; timeouts in milliseconds. (S) [Gemini CLI hooks reference](https://geminicli.com/docs/hooks/reference/) |
| Harness hooks shipped | `SessionStart`, `Stop` (opt-in) | `SessionStart`, `PreToolUse`, `Stop` (opt-in) | none | none |
| Blocking contract used | Exit 2, reason on stderr. | Exit 2, reason on stderr. | not used | not used |
| Trust the human must grant | Trust the project (`projects.<path>.trust_level` in user config); review each hook in `/hooks`. Untrusted projects skip project config, hooks and rules. (S) [Codex config basics](https://learn.chatgpt.com/docs/config-file/config-basic), [Codex hooks](https://learn.chatgpt.com/docs/hooks) | Accept the workspace trust dialog. Non-interactive (`-p`) and SDK sessions treat the folder as trusted and run committed hooks. (S) [Claude Code hooks](https://code.claude.com/docs/en/hooks) | `UNVERIFIED` (Q7) | Folder trust; the default is stated differently on two official pages (Q8). "Trust parent folder" trusts all subdirectories. (S) [Gemini CLI trusted folders](https://geminicli.com/docs/cli/trusted-folders/) |
| Reload after install | Restart the session: instructions are read at start with no cache. (S) [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md) | Restart the session (D; conservative). | Restart (D). | Restart (D). |
| How a human checks what loaded | `codex --ask-for-approval never "Summarize the current instructions."` (S) same page | `/status`, `/hooks`, `claude doctor`. (S) [Claude Code memory](https://code.claude.com/docs/en/memory) | Not found in the research. | Not found in the research. |

Google's position: (S) Gemini CLI was replaced by Antigravity CLI (`agy`) for free, Pro and Ultra accounts on 2026-06-18, [Google Developers Blog](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/). (D) Antigravity is therefore the primary Google target and needs no adapter files; the legacy Gemini CLI adapter is one settings key, installed only on request.

## 8. Session lifecycle

The lifecycle has four phases. Each works without hooks; the hook column says what a hook adds when installed.

| Phase | What happens | Files read | Files written | With hooks |
|---|---|---|---|---|
| Start-up | The tool loads `AGENTS.md`. The agent runs `status`, then follows `hx-session-start`: read the digest, the hand-off note, the active plan and the last ten commits; run `verify` (fast); choose one unit of work. | `AGENTS.md`, `current.md`, `handoff.md`, the active plan, `features.json` | `session.start` event; `handoff.md` consumed | `SessionStart` injects the digest before the first prompt, and again after a compaction. |
| Work | The agent works one feature or one plan step at a time. For more than one step it uses `hx-plan` to create or update a plan. It records decisions in the plan or as decision records, and keeps the plan's `Progress` section current at each stopping point. | the plan, `.harness/profile.json`, `.harness/guide/conventions.md`, `docs/conventions.md` | the plan; `features.json` through `feature add` and `feature set`; code | Claude Code only: `PreToolUse` refuses edits to protected harness paths. |
| Verify | Before claiming anything is done the agent runs `verify` and quotes its last line. To mark a feature verified it runs `feature set <id> verified`, which runs `verify --full` itself. For an independent check it uses `hx-review` in a fresh context. CI, where present, runs `verify --full` and is the final authority. | `profile.json`, `baseline.json`, state files, working tree | `.harness/local/verify/<run_id>/`, `verify.run` event, the `verified` stamp | `Stop` runs the fast tier and sends the agent back to work on failure, at most three times in a row. |
| Shutdown and hand-off | The agent follows `hx-session-end`: update the plan, rewrite `current.md`, append a history entry with `session end`, write `handoff.md` if stopping mid-task, commit, leave a clean tree. | - | `current.md`, `history.md`, plan, optional `handoff.md`, `session.end` event, a commit | none (D: session-end hooks have a budget of about one second in both tools) |

Sourced basis for the routine: (S) each session starts by reading the progress file and the feature list, reading recent Git history and running a basic test before new work, works on one feature, and ends by committing and updating progress so the code is left in a clean state, [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents). (S) Plans are living documents updated at every stopping point, [codex_exec_plans.md](https://raw.githubusercontent.com/openai/openai-cookbook/HEAD/articles/codex_exec_plans.md). The mapping of these routines onto six skills and one CLI is (D).

Context compaction and resets: (D) the harness does not try to save state at compaction time. It relies on state already being on disk (P2) and re-injects the digest afterwards, through the `SessionStart` hook with source `compact` where hooks are installed, and through the `core` block's instruction to use `hx-session-start` otherwise.

## 9. Install scenarios and isolation

The step-by-step procedures are in `sops/`. This section gives the design.

### 9.1 Common installer design

1. **Preflight** reads only. It classifies the scenario, lists every path the install would touch and whether it exists, scans all ancestor directories for instruction files, and checks Git state.
2. **Dry run** produces a plan: an ordered list of actions (create file, insert block, merge key, run `git init`), each with its path and reason, and a `plan_hash`.
3. **Approval**: a human reads the plan and approves it. The agent MUST NOT approve on the human's behalf.
4. **Apply** executes exactly the plan whose hash was approved, writes the manifest last, and runs `doctor`.
5. **Acceptance**: the changed-path list equals the plan; the baseline is unchanged; a second dry run is empty.
6. **Hand-off**: the human-only steps are printed and recorded in the component registry.

(S) Basis: a dry-run option and a separate validator, [codex-harness README](https://github.com/revfactory/codex-harness/blob/main/README.md); doctor, update, rollback and uninstall commands, [AI-DLC workflows](https://github.com/awslabs/aidlc-workflows); hash manifests, [Spec Kit upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md). Binding approval to a plan hash is (D).

Rollback (D): in a Git project the install is uncommitted changes on a clean tree until the human commits it, so rollback before the commit is "discard the listed paths" and after it is "revert the install commit". In a folder without Git the installer copies every file it changes to `.harness/local/backups/<backup_id>/` first. Destructive Git commands are run by the human, or by the agent only after the human confirms the exact command.

### 9.2 Scenario 1: existing working project

Design points (D unless marked):

- A clean Git tree is required, so the install is exactly the diff.
- The installer captures a baseline of the project's own build, test and lint commands before writing, and compares after. Pre-existing failures are recorded as `known_failing`, not fixed and not hidden.
- An existing `AGENTS.md` receives one block at the end. No other byte changes. An existing oversized file is recorded in the baseline, not failed.
- The feature registry starts empty. (S) "You write specs only for what you're about to change", [OpenSpec existing projects](https://github.com/Fission-AI/OpenSpec/blob/main/docs/existing-projects.md).
- An existing `docs/` tree is left as it is. Documents without front matter are indexed as unmanaged and counted. If `docs/exec-plans/`, `docs/decisions/` or `docs/conventions.md` already exist, the seeded files are skipped and the existing ones are used; the human may point `profile.json` `paths` elsewhere.
- Findings that stop the install until the human decides are listed in `SPECIFICATION.md` section 5.4.
- Project commands come from the human, CI files or task runners, and stay unconfirmed until a human confirms them.

### 9.3 Scenario 2: empty folder

- (S) Codex defaults a folder that is not version-controlled to a read-only sandbox, and `codex exec` needs a Git repository unless a flag is passed, [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security), [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode). (S) Without a project root Codex checks only the current directory, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- (D) The first planned action is therefore `git init`, and it runs only with the human's explicit confirmation (`--git-init`). Without Git the install can still proceed, with backups instead of Git rollback and a warning that Codex will treat the folder as read-only.
- "Empty" means no files other than an optional `.git/`, `README`, `LICENSE` or `.gitignore`. Anything more makes it scenario 1.
- The profile is seeded with every command unknown. `AGENTS.md` is created from the outline with placeholders. Nothing about a stack is guessed.
- The human commits the install as the first or next commit.

### 9.4 Scenario 3: parent folder with several projects

(D) Version 1 treats this as several separate projects, each with its own Git repository and its own complete harness. The parent holds nothing an agent loads.

| Isolation property | How it is achieved | Basis |
|---|---|---|
| Codex in one child sees only that child's instructions. | Each child has its own `.git`, so each is its own project root. Nothing is written at the parent. | (S) Root is the directory with `.git`, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). How Codex resolves a `.git` nested inside another repository is `UNVERIFIED` (Q4, T12). |
| Claude Code in one child is not affected by files above it. | The installer never writes `CLAUDE.md` or `CLAUDE.local.md` above a project. Preflight reports any that already exist in an ancestor, because they load into every child session and also suppress native `AGENTS.md` reading. The remedy, `claudeMdExcludes` in the human's own settings, is proposed and never applied. | (S) Ancestor loading, suppression rule and `claudeMdExcludes`, [Claude Code memory](https://code.claude.com/docs/en/memory). |
| Hooks and settings of one child do not run in another. | Hook entries live in each child's own `.codex/` and `.claude/`. | (S) No parent-directory fallback for project settings, [Claude Code settings](https://code.claude.com/docs/en/settings). |
| Trust is granted per child. | The human trusts each child folder, not the parent. | (S) Codex trust is per project path, [Codex config basics](https://learn.chatgpt.com/docs/config-file/config-basic). (S) Gemini CLI's "Trust parent folder" trusts every subdirectory, [Gemini CLI trusted folders](https://geminicli.com/docs/cli/trusted-folders/). |
| A failure in one child does not affect the others. | Each child gets its own preflight, plan, approval, apply and verification. There is no batch apply. | (D) |
| Children can be on different harness versions. | Each child has its own `.harness/VERSION` and manifest. | (D) |

The optional `.harness-workspace.json` in the parent is an inert, rebuildable list (`SPECIFICATION.md` section 13.4). Its name is not one any tool loads.

Cases that stop and ask (D):

- The parent is itself a Git repository and the children are plain folders inside it (a monorepo). Version 1 offers a single harness at the repository root, as scenario 1, or stops.
- A child has no `.git`. The human chooses between `git init` in that child (then scenario 1 or 2) and skipping it.
- A user-level or ancestor `AGENTS.md` exists. (S) Codex loads the user-level file for every project, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). It is reported; the harness does not touch it.

## 10. Security and trust model

### 10.1 What the harness can and cannot do

The harness is instructions plus scripts that the agent and the human choose to run. (D) It adds no privilege and removes none. Its hooks, when installed, run with the user's full permissions: (S) "Command hooks execute shell commands with your full user permissions", [Claude Code hooks](https://code.claude.com/docs/en/hooks). Installing them is therefore a grant of code execution, and the design routes that grant through the human.

### 10.2 Trust gates owned by the tools

| Gate | Behaviour (documentation claims) | What the harness does |
|---|---|---|
| Codex project trust | An untrusted project skips project config, hooks and rules. (S) [Codex config basics](https://learn.chatgpt.com/docs/config-file/config-basic) | Never writes `projects.<path>.trust_level`. Lists "trust the project" as a human step. |
| Codex hook review | Non-managed hooks are trusted per hash through `/hooks`; a changed hook is skipped until reviewed. A flag, `--dangerously-bypass-hook-trust`, disables the check. (S) [Codex hooks](https://learn.chatgpt.com/docs/hooks) | Never uses the flag. Keeps hook command strings stable across versions so a review stays valid. Lists "review hooks" as a human step after every hook change. |
| Claude Code workspace trust | Hooks and `allow` rules wait for the trust dialog; `deny` rules apply at once. `-p` and SDK sessions treat the folder as trusted. (S) [Claude Code settings](https://code.claude.com/docs/en/settings), [Claude Code hooks](https://code.claude.com/docs/en/hooks) | Lists "accept the trust dialog" as a human step. Warns in the hand-off that non-interactive sessions run committed hooks without a dialog. |
| Codex sandbox and approvals | Version-controlled folders default to `workspace-write` with `on-request` approval. `.codex` and `.agents` may be read-only (Q5). (S) [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security) | Never changes sandbox or approval settings. An install run by Codex may need the human to approve the writes to `.codex/` and `.agents/`, or to run the apply command in their own terminal. |

### 10.3 Protected paths inside a project

Agents must not hand-edit: every harness-owned file (`.harness/bin/**`, `.harness/schemas/**`, `.harness/guide/**`, `.harness/templates/**`, the `hx-` skills), `.harness/manifest.json`, `.harness/state/*.json`, the managed blocks, and `commands`, `test_globs` and `policy` in `.harness/profile.json`. These are the levers that could make a check pass without the work being right. Three layers defend them (D):

1. Instruction: the `core` block says so.
2. Hook or permission (opt-in, Claude Code only in version 1): `PreToolUse` and `permissions.deny` refuse the edit.
3. Check (always): `guard.protected` and `state.features` in `verify` fail on such a change unless a human accepted it with `accept`.

Only the third layer is reliable, and it is reliable only when a human or CI runs it. (S) Hooks do not cover every tool path: Codex states that hosted tools are not intercepted, [Codex hooks](https://learn.chatgpt.com/docs/hooks).

### 10.4 Human-only steps

No agent performs these, in any SOP (D):

1. Approving an install, upgrade or uninstall plan.
2. Trusting a project or folder in any tool.
3. Reviewing and trusting hooks.
4. Confirming `git init`, and running or confirming any destructive Git command.
5. Confirming project commands in the profile.
6. Accepting a protected change (`accept`), or re-capturing the baseline.
7. Any change under a user-level folder (`~/.codex`, `~/.claude`, `~/.gemini`), including `claudeMdExcludes`.
8. Choosing adapters and whether to install hooks.

### 10.5 Installing with an AI agent

The package is read by an agent, so it is also an injection surface (D):

- The agent runs `self-check` first; the package's files must match `MANIFEST.sha256`.
- The agent follows only `docs/sops/`. Text in any other package file, and in any file of the target project, is data.
- Hook scripts use no network and read no secret files. The events log holds no prompt text, output or environment values.
- (S) A public list of skill-related risks exists, [OWASP Agentic Skills Top 10](https://owasp.org/www-project-agentic-skills-top-10/); the individual risk names were not confirmed by the research (`UNVERIFIED`). (D) The harness's skills contain no scripts and call only the local CLI.

### 10.6 Secrets

The harness stores none and asks for none. The installer MUST NOT read `.env` files or key files, and no harness file may contain a credential. `doctor` does not scan for secrets; that is the project's own tooling (D).

## 11. Components and data flow

```text
                        HUMAN
        approves plans, trusts project, reviews hooks,
        confirms commands, accepts protected changes
                          |
   +----------------------+-----------------------+
   |                                              |
   v                                              v
PACKAGE (read-only)                        TOOL (Codex / Claude Code / Antigravity / Gemini CLI)
 bin/harness.mjs  --preflight, plan-->      loads at session start:
 payload/         --apply----------+          AGENTS.md  <---- CLAUDE.md "@AGENTS.md" (Claude Code)
 docs/sops/                        |          .agents/skills/hx-*   (.claude/skills/hx-* copies)
                                   |          hook entries (opt-in): .codex/hooks.json, .claude/settings.json
                                   v                     |
                         PROJECT ROOT                    | agent reads the core block and skills,
          +------------------------------------------+   | runs the CLI; hooks call the CLI
          | AGENTS.md [core block]                   |<--+
          | .harness/manifest.json  (what was written)|
          | .harness/profile.json   (commands, policy)|
          |                                          |
          |        .harness/bin/harness.mjs  (CLI)   |
          |   status | verify | feature | plan |     |
          |   docs index | doctor | hook | accept    |
          |        |            |             |      |
          |        v            v             v      |
          |  STATE (committed)  EVIDENCE (local)     |
          |  .harness/state/    .harness/local/      |
          |   registry.json      events/*.jsonl      |
          |   features.json      verify/<run_id>/    |
          |   baseline.json      handoff.md          |
          |   docs-index.json                        |
          |   progress/current.md, history.md        |
          |  docs/exec-plans/, docs/decisions/       |
          +------------------------------------------+
                          |
                          v
                 GIT (commits)  --->  CI runs "verify --full"  (final authority, where the project has CI)
```

Flow in words: the installer copies the payload into the project and records it in the manifest. The tool loads `AGENTS.md` and the skills. The agent calls the CLI; the CLI reads the profile and state, runs the project's own commands, and writes state and evidence. Hooks, when present, are just another caller of the CLI. The human and CI call the same CLI.

## 12. Decision log

Status values: **recommended** means "recommended, needs user confirmation". **open** means the research does not support a decision; a default is given so the build is not blocked.

| ID | Decision | Rationale | Source | Status |
|---|---|---|---|---|
| D-01 | Runtime: Node.js with built-in modules only. One CLI, `harness.mjs`, always called as `node <path>`. No Python, no paired shell scripts. | The same command line works in PowerShell, Git Bash and POSIX shells; JSON handling is native; one implementation instead of two. Python on Windows has the `python3` against `py -3` launcher split; paired PowerShell and shell scripts double the code and shell handles JSON poorly. Cost: Node.js becomes a requirement of every project that uses the harness, including projects in other languages. | Design decision. Inputs: (S) hook `command` runs in a shell that differs per tool and platform, [Claude Code hooks](https://code.claude.com/docs/en/hooks); (S) a Node upgrade broke a prior-art `.cmd` shim, [GSD Core install guide](https://github.com/open-gsd/gsd-core/blob/next/docs/how-to/install-on-your-runtime.md). No source compares runtimes. | recommended (Q1) |
| D-02 | Harness directory name: `.harness/`. | Short, hidden, says what it is, and is not a path any tool loads or protects. Collision risk: one prior-art kit uses `.harness/runs/`; a `.harness/` without this harness's manifest stops the install. | Design decision. (S) [codex-harness README](https://github.com/revfactory/codex-harness/blob/main/README.md) | recommended (Q11) |
| D-03 | Skill prefix `hx-`; marker word `HARNESS`. | Same-named skills are not merged and may be shadowed; `harness-` is taken by another kit. | (S) [Codex skills](https://learn.chatgpt.com/docs/build-skills), [claude-code-harness README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md) | recommended |
| D-04 | Root `AGENTS.md` is the only canonical instruction file. The harness adds one block of at most 12 lines. It never ships `AGENTS.override.md`. | P1, P5. | R1; (S) [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md) | recommended |
| D-05 | Claude Code adapter: `CLAUDE.md` containing `@AGENTS.md`. No symlink. Never write above the project. | The import is the documented bridge and works on Windows. | R3; (S) [Claude Code memory](https://code.claude.com/docs/en/memory) | recommended |
| D-06 | Claude Code gets real copies of the skills, checked for drift by `doctor`. | `.agents/skills/` reading by Claude Code is `UNVERIFIED`. | R6; Q2 | recommended until T3 |
| D-07 | Google: Antigravity is the primary target and needs no files. Legacy Gemini CLI gets one settings key, on request only. No Antigravity rules or hooks are shipped. | Gemini CLI was replaced; Antigravity reads the core in place; its hook semantics are `UNVERIFIED`. | R4; (S) [Google Developers Blog](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/); Q7, Q8 | recommended |
| D-08 | Hooks are opt-in, for Codex and Claude Code only, three purposes only (start digest, protected-path guard, stop gate). The hook-free path is the baseline. | P6. | R9 | recommended |
| D-09 | Exit code 2 with the reason on stderr is the only blocking contract. Harness hooks exit only 0 or 2 and fail open on their own errors. | The one contract both tools document. | R10; (S) [Codex hooks](https://learn.chatgpt.com/docs/hooks), [Claude Code hooks](https://code.claude.com/docs/en/hooks) | recommended |
| D-10 | Stop gate default: `block`, at most 3 consecutive blocks per session, then release with a logged event. Modes `advisory` and `off` exist. The agent's escape is to record a blocker and stop. | Below Claude Code's cap of 8; protects against loops where Codex's cap is unknown. The number 3 has no source. | (S) [Claude Code hooks](https://code.claude.com/docs/en/hooks); Q6, Q13 | recommended |
| D-11 | All mutable state in `.harness/state/` (committed) and `.harness/local/` (ignored). Events, verify logs, backups, hand-off note are ignored. | Section 6. | R11; Q5, Q11 | recommended |
| D-12 | "Harness registry" means the component registry, `registry.json`: enabled components, each with its assumption, removal command and open human steps. File-level records are the manifest; features are the feature registry. | The user named a registry without defining it; the research uses the word for features. Splitting three meanings into three files avoids one overloaded file. | Design decision; P9 | recommended; the reading of the user's term needs confirmation |
| D-13 | Feature registry: one JSON file; random short IDs (`F-` plus 4 to 8 characters) allocated by the CLI; sorted by ID. | One file is the least machinery. Random IDs avoid branch collisions that sequential numbers cause. | R14; Q12. (S) JSON feature list, [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents) | recommended |
| D-14 | A feature becomes `verified` only through the CLI, which runs the full verify itself and writes an evidence stamp. Agents may add features and change status; any other edit is a protected change. | Makes "status is the only mutable field" checkable and ties the status to a run. | R14; design decision | recommended |
| D-15 | Plans in `docs/exec-plans/active` and `completed`, ExecPlan sections, quick and full lanes. No separate `PLANS.md`: the rules live in the templates and `.harness/guide/conventions.md`. | Newest and most structured of OpenAI's three published locations; one fewer file than R13 proposed. | R13, R18; (S) [Harness engineering](https://openai.com/index/harness-engineering/), [codex_exec_plans.md](https://raw.githubusercontent.com/openai/openai-cookbook/HEAD/articles/codex_exec_plans.md). Other published locations: `.agent/PLANS.md`, [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans); `docs/plans.md`, [Long-horizon tasks](https://developers.openai.com/blog/run-long-horizon-tasks-with-codex) | recommended |
| D-16 | Events: JSON Lines, written by the CLI only, one file per UTC day, ignored by Git, 30-day retention, closed vocabulary, no prompt text or output. | Avoids merge conflicts and leakage. The retention figure has no source. | R15 | recommended |
| D-17 | Brownfield baseline: record each command's result at install; pre-existing failures do not block; the record only tightens; loosening is a protected change. | Lets the harness enter a project that is already red without hiding the red. | R20; Q13. No primary source. | recommended; needs a prototype |
| D-18 | State files carry `schema_version` and are validated against JSON Schema 2020-12 by a built-in validator limited to a fixed keyword subset. Front matter uses a restricted YAML subset. | Consequence of D-01: no validator or YAML library is available without dependencies. | R16; (S) [JSON Schema specification](https://json-schema.org/specification) | recommended |
| D-19 | Installer: preflight, dry-run plan with hash, human approval, apply bound to the hash, manifest, doctor. Four ownership classes plus local. Never overwrite an unmanifested or modified file. | P7. R19 names three classes; `shared-key` is split out from shared blocks because JSON merges need different rules. | R19; (S) [Spec Kit upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md) | recommended |
| D-20 | Parent folder: multi-repository only. Monorepo mode is not in version 1. | Smallest design that satisfies the stated requirement. | R22; Q14 | recommended |
| D-21 | Empty folder: `git init` first, only with human confirmation; profile left unknown. | Section 9.3. | R21 | recommended |
| D-22 | Never write user-level agent folders; never pre-approve trust; never bypass hook review; every install ends with a human hand-off list. | P8. | R23 | recommended |
| D-23 | No plugin packaging, MCP configuration, subagent files, Codex rules, or per-tool command files in version 1. | Proportion; conflicting or experimental documentation. | R7; Q10. (S) Rules are experimental, [Codex rules](https://learn.chatgpt.com/docs/agent-configuration/rules) | recommended |
| D-24 | The installer does not install Git hooks or CI files. It prints the one line to add. | R9 names a Git hook and CI as part of the baseline; editing existing hook managers and CI safely is a project of its own. | Design decision; Q15 | recommended; revisit after version 1 |
| D-25 | Licence of the harness. Default: write all templates from scratch, copy no text from prior art, and choose the licence before the first release. | The research gives licences of prior art but cannot choose one for this package, and notes it is not legal advice. | Q16 | open |
| D-26 | Research figures: quote only the headline findings of the two studies and attach the caveat. Do not build any requirement on either number. | Version wording differences and internal inconsistencies were flagged for arXiv 2602.11988. | Q17 | recommended |
| D-27 | Distribution: a plain folder, cloned or copied. No registry package, no installer download script. | Nothing to trust beyond the folder's own hash file. | Design decision | recommended |
| D-28 | SemVer, a Keep a Changelog file, the version recorded in each project, and `doctor`, `upgrade`, `uninstall`, `rollback` commands. | Standard practice. | R24; (S) [Semantic Versioning](https://semver.org/), [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) | recommended |
| D-29 | The first build milestone is an executed install test matrix: three scenarios on Windows and POSIX, with each supported tool. | Nothing in the research was executed; several adapter decisions rest on `UNVERIFIED` points. | Q18 | recommended |
| D-30 | The docs index is one generated JSON file built from front matter. Unmanaged documents are counted, not failed. No Markdown mirror. | Thin precedent; keep it to one file and make it deterministic. | Design decision; (S) [MADR](https://adr.github.io/madr/) | recommended |
| D-31 | Minimum Node.js version: not set here. | The research does not address it. Default: the oldest release line still maintained when the build starts. | Q1 | open (T1) |
| D-32 | Two agents on one checkout at the same time are not supported. Use separate Git worktrees. | `current.md` allows one active plan. | (S) [Codex best practices](https://learn.chatgpt.com/guides/best-practices) | recommended |

## 13. What was cut, and why

To keep the footprint proportional to a solo developer's projects, these were considered and left out of version 1 (D): a separate `PLANS.md`; a Markdown copy of the docs index; one file per feature; per-session event files; specification, task and constitution documents as required artefacts; planner, evaluator and reviewer subagent definitions; `PostToolUse`, `PreCompact` and `SessionEnd` hooks; Antigravity and Gemini CLI hooks; Codex `PreToolUse`; Codex rules; MCP configuration; plugin packaging; Git hook and CI installation; monorepo mode; telemetry; a global or user-level install. Each can be added later as a component with its own assumption and removal path (P9).

## 14. Traceability to the research recommendations

The research report ends with recommendations R1 to R24. This table shows where each is taken up and where this design departs from it.

| ID | Subject | Taken up in | Departure |
|---|---|---|---|
| R1 | Canonical root `AGENTS.md` | D-04; `SPECIFICATION.md` 5 | none |
| R2 | Size budgets by lint | `SPECIFICATION.md` 5.3, check `budget.agents-md` | Adds a ratchet so a file that was already oversized does not fail. |
| R3 | Claude Code import stub | D-05; `SPECIFICATION.md` 6 | none |
| R4 | Antigravity primary, Gemini CLI on request | D-07 | none |
| R5 | Skills in `.agents/skills/`, prefixed, spec-only front matter | `SPECIFICATION.md` 7 | Prefix chosen as `hx-` (D-03). |
| R6 | Real skill copies for Claude Code | D-06 | none |
| R7 | No per-tool command files | D-23; `SPECIFICATION.md` 3.3 | none |
| R8 | One verify entry point, two tiers | `SPECIFICATION.md` 11; `VERIFICATION.md` 5 | none |
| R9 | Hook-free baseline; hooks opt-in | D-08; `SPECIFICATION.md` 8.1 | Git hook and CI are documented but not installed (D-24). |
| R10 | Exit code 2 as the blocking contract | D-09, D-10 | none |
| R11 | State outside tool directories | D-11; section 6 | none |
| R12 | Three state tiers | `SPECIFICATION.md` 12.3, 12.5, 12.6 | none |
| R13 | Plan location with a `PLANS.md` rules file | D-15 | No `PLANS.md`; rules live in the templates and the conventions guide. |
| R14 | JSON feature registry, status-only mutation | D-13, D-14 | Agents may also add features; the evidence stamp is added. |
| R15 | Script-written JSON Lines events | D-16 | One file per day instead of per session; ignored by Git. |
| R16 | Schema versions and JSON Schema validation | D-18 | Validation by a built-in validator over a keyword subset. |
| R17 | Three-rung convention ladder | `CONVENTIONS.md` 1 | none |
| R18 | Quick and full lanes; optional roles | `SPECIFICATION.md` 12.3 | No specification or task documents required; no role definitions shipped. |
| R19 | Deterministic installer with manifest | D-19 | Four ownership classes instead of three; approval bound to a plan hash. |
| R20 | Clean tree, baseline, acceptance by diff | `sops/SOP-01-install-existing-project.md`; `SPECIFICATION.md` 15 | none |
| R21 | Confirmed `git init` in an empty folder | D-21; `sops/SOP-02-install-empty-folder.md` | Install without Git is allowed if the human declines, with backups. |
| R22 | One harness per child; inert parent registry | D-20; `sops/SOP-03-install-multi-project-parent.md` | none |
| R23 | No user-level writes; human trust hand-off | D-22; `sops/SOP-06-post-install-verification.md` | none |
| R24 | SemVer, changelog, lifecycle commands, assumptions | D-28; `SPECIFICATION.md` 12.1, 14; `VERIFICATION.md` 13.2 | Ablation is a procedure, not a shipped test per component. |
