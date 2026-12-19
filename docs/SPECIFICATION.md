# Harness specification

Status: design draft, 2026-12-11. Nothing in this document has been built or executed.
As built: `docs/LEAN-DESIGN.md` (version 1.4.0). Several features at once (parallel features, team
mode): `INSTALL.md` section W and `docs/specs/2026-12-14-team-mode-design.md`.

This is the normative contract for the harness package: what it installs, the formats of its files, and the behaviour of its commands. `ARCHITECTURE.md` explains why; this file says what. Where the two disagree, fix both; neither overrides the other.

## 1. Reading rules

**Requirement words.** MUST, MUST NOT, SHOULD, SHOULD NOT and MAY are used as requirement levels: MUST is an absolute requirement, SHOULD a strong default that needs a stated reason to break, MAY an option.

**Labels.** Every statement about an external tool is one of:

- **(S)** a sourced documentation claim, followed by its link. Sources were read as documentation on 2026-12-11; none was executed against an installed agent.
- **(D)** a design decision of this document set. It is not documented by any vendor.
- `UNVERIFIED` a point the research could not confirm on a fetched page. A requirement that depends on one names the open question (`Q1` to `Q18`, or `T1` to `T12` in `OPEN-QUESTIONS.md`).

Requirements in this file are design decisions unless marked (S).

**Terms.**

| Term | Meaning |
|---|---|
| Harness | The files, commands and conventions this package installs to guide and check AI coding agents in one project. |
| Package | The distributable harness folder (see `ARCHITECTURE.md` section 5.1). |
| Project | One target folder with its own harness. Its top folder is the project root. |
| Tool | An AI coding agent product: OpenAI Codex, Claude Code, Antigravity CLI (`agy`), or legacy Gemini CLI. |
| Core | The tool-neutral part of the harness: instruction block, skills, CLI, state, docs skeleton. |
| Adapter | The small set of tool-specific files that makes one tool use the core. |
| CLI | The harness command-line program, `harness.mjs`, run with Node.js. |
| Managed block | A marker-delimited region the harness owns inside a file the project owns. |
| Manifest | `.harness/manifest.json`: the record of every file, block and key the installer wrote. |
| Registry | `.harness/state/registry.json`: the list of harness components enabled in this project. Not the feature registry and not the manifest. |
| Feature registry | `.harness/state/features.json`: the list of features and their status. |
| Workspace registry | `.harness-workspace.json` in a parent folder: an optional, rebuildable list of child projects. |
| Profile | `.harness/profile.json`: the project's stack, commands, paths and policy. |
| Verify | The single check command, `harness.mjs verify`, with a fast and a full tier. |
| Baseline | `.harness/state/baseline.json`: verify results recorded at install, used so that pre-existing failures do not block. |
| Session | One run of a tool on the project, from start to exit. |

## 2. Runtime and command form

1. The CLI MUST run on Node.js using only Node built-in modules. It MUST NOT need `npm install`, a network connection, or any other runtime. (D; recommended, needs user confirmation; see decision D-01 in `ARCHITECTURE.md` and Q1.)
2. The minimum Node.js version MUST be stated in the package `README.md` and checked by `doctor`. The number is not set by the research and is settled at build time (T1).
3. Every command in instruction files, skills, hooks and SOPs MUST use the explicit form `node <path>/harness.mjs <command>`. The harness MUST NOT rely on an executable bit, a shebang, a `.cmd` shim, or a shell alias. (D. Reason: (S) the executable bit and symlinks are unreliable on Windows, and one prior-art project records a Node upgrade breaking its `.cmd` shim, [GSD Core install guide](https://github.com/open-gsd/gsd-core/blob/next/docs/how-to/install-on-your-runtime.md).)
4. In a project the command is `node .harness/bin/harness.mjs <command>`, run from the project root. In the package it is `node bin/harness.mjs <command> --target <project root>`, run from the package root.
5. All paths written into any harness file MUST be relative to the project root, use forward slashes, and contain no `..` segment, drive letter or leading slash. The same rule is in the schemas as `relpath`.

## 3. Installed layout

### 3.1 Ownership classes

Every installed path has exactly one class. (D, adapted from the three classes in the research report and from (S) [Spec Kit upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md).)

| Class | Meaning | Install | Upgrade | Uninstall |
|---|---|---|---|---|
| `owned` | Harness content. The project does not edit it. | Created. If the path exists and is not in the manifest: stop. | Replaced only if its current SHA-256 equals the manifest value; otherwise stop. | Deleted only if its SHA-256 equals the manifest value; otherwise kept and reported. |
| `seeded` | Created once, then belongs to the project (or to the CLI as state). | Created only if missing. An existing file is never changed. | Never replaced. Format changes happen only through a schema migration. | Kept, unless `--purge` is given. With `--purge`: deleted if under `.harness/`; a seeded file elsewhere is deleted only if it is unmodified since install. |
| `shared-block` | A managed block inside a project-owned file. | Block inserted; nothing else in the file changes. | Block body replaced if its hash equals the manifest value; otherwise stop. | Block removed. The file is deleted only if the installer created it and nothing else is left in it. |
| `shared-key` | Values merged into a project-owned JSON file. | Exact values appended; the file is re-parsed after writing. | Recorded values replaced; other content untouched. | Exactly the recorded values removed. The file is deleted only if the installer created it and it is then empty. |
| `local` | Machine-local working files under `.harness/local/`. Not in the manifest. | Folder created. | Untouched. | Deleted, except `backups/` in a target without Git, which is kept and reported. |

### 3.2 Paths

"Git" says whether the path is committed. "Edited by" lists who may change the file after install: `installer`, `CLI` (a harness command), `agent`, `human`. A human may edit anything; the column names the normal editor.

**Root and tool-mandated paths**

| Path | Purpose | Class | Format and limit | Git | Edited by |
|---|---|---|---|---|---|
| `AGENTS.md` | The one canonical instruction file. The harness contributes the block `core`. | `shared-block` | Markdown. Whole file: target 100 lines, hard limit 200 lines and 24,000 bytes (section 5.3). Block: at most 12 lines. | yes | human, agent (outside the block); installer (block) |
| `CLAUDE.md` | Claude Code adapter: imports `AGENTS.md`. Present only with `adapter-claude`. | `owned` if the installer created it; `shared-block` (block `claude-import`) if it already existed | Markdown. New file is exactly one line, `@AGENTS.md`. | yes | installer; human may add Claude-only lines below |
| `.gitignore` | Ignores `.harness/local/`. Block `gitignore`. | `shared-block` | Text, hash-style markers. | yes | installer (block) |
| `.gitattributes` | Line-ending and merge rules for harness paths only. Block `gitattributes`. | `shared-block` | Text, hash-style markers. | yes | installer (block) |
| `.agents/skills/hx-*/SKILL.md` | The six harness skills (section 7). Read in place by Codex and Antigravity. | `owned` | Agent Skills format; each under 200 lines. | yes | installer |
| `.claude/skills/hx-*/SKILL.md` | Byte-identical copies of the skills for Claude Code. Only with `adapter-claude`. | `owned` | Same. | yes | installer |
| `.codex/hooks.json` | Codex hook entries. Only with `hooks-codex`. | `shared-key` | JSON. | yes | installer |
| `.claude/settings.json` | Claude Code hook entries and deny rules. Only with `hooks-claude`. | `shared-key` | Strict JSON. | yes | installer |
| `.gemini/settings.json` | `context.fileName` entry. Only with `adapter-gemini-legacy`. | `shared-key` | JSON. | yes | installer |

**Harness directory**

| Path | Purpose | Class | Format and limit | Git | Edited by |
|---|---|---|---|---|---|
| `.harness/README.md` | What the harness is, the command list, where everything lives. | `owned` | Markdown, under 80 lines. | yes | installer |
| `.harness/VERSION` | Installed harness version, one line. | `owned` | SemVer string. | yes | installer |
| `.harness/manifest.json` | Install manifest (section 13). Not listed inside itself. | written by installer | JSON, `manifest.schema.json`. | yes | installer only |
| `.harness/profile.json` | Project profile (section 9). | `seeded` | JSON, `profile.schema.json`. | yes | human; agent only with human confirmation |
| `.harness/bin/harness.mjs`, `.harness/bin/lib/*.mjs` | The CLI. | `owned` | JavaScript modules, no dependencies. | yes | installer |
| `.harness/schemas/*.schema.json` | The twelve schemas (section 16). | `owned` | JSON Schema 2020-12. | yes | installer |
| `.harness/guide/conventions.md` | Conventions the harness asks agents to follow (content: `CONVENTIONS.md`). | `owned` | Markdown, under 150 lines. | yes | installer |
| `.harness/templates/exec-plan.md`, `exec-plan-quick.md`, `decision.md`, `doc.md` | Templates for plans, decision records and documents. | `owned` | Markdown. | yes | installer |
| `.harness/state/registry.json` | Component registry (section 12.1). | `seeded` | JSON, `registry.schema.json`. | yes | CLI |
| `.harness/state/features.json` | Feature registry (section 12.2). | `seeded` | JSON, `features.schema.json`. | yes | CLI only |
| `.harness/state/baseline.json` | Verification baseline (section 11.5). | `seeded` | JSON, `baseline.schema.json`. | yes | CLI only |
| `.harness/state/docs-index.json` | Structured docs index (section 12.8). | `seeded` | JSON, `docs-index.schema.json`. Generated. | yes | CLI only |
| `.harness/state/progress/current.md` | Current working state (section 12.5). | `seeded` | Markdown with front matter; at most 100 lines. | yes | agent, CLI |
| `.harness/state/progress/history.md` | Session history, append-only (section 12.6). | `seeded` | Markdown; rotated above 500 lines. | yes | agent, CLI |
| `.harness/state/progress/archive/history-YYYY-MM.md` | Rotated history. Created on rotation. | state | Markdown. | yes | CLI |
| `.harness/local/` | Machine-local files. | `local` | - | no | CLI |
| `.harness/local/events/YYYY-MM-DD.jsonl` | Events log (section 12.4). | `local` | JSON Lines, `event.schema.json` per line. | no | CLI only |
| `.harness/local/verify/<run_id>/` | Evidence of one verify run: `summary.json` and one `.log` per command. | `local` | `verify-summary.schema.json`. | no | CLI only |
| `.harness/local/backups/<backup_id>/` | Copies of files changed by install, upgrade or uninstall in a non-Git target. | `local` | Mirror of project-relative paths. | no | installer |
| `.harness/local/handoff.md` | Transient hand-off note (section 12.7). | `local` | Markdown, under 60 lines. | no | agent, CLI |
| `.harness/local/gate.json` | Stop-gate counter for the current session. | `local` | JSON, internal. | no | CLI only |

**Project documents.** Default paths; each can be changed in `profile.json` `paths`.

| Path | Purpose | Class | Format and limit | Git | Edited by |
|---|---|---|---|---|---|
| `docs/conventions.md` | Project-specific conventions. Seeded with front matter and one placeholder line. | `seeded` | Markdown with front matter. | yes | human, agent |
| `docs/exec-plans/active/` | One living plan per work item (section 12.3). Seeded with `.gitkeep`. | `seeded` | Markdown with front matter. | yes | agent, CLI |
| `docs/exec-plans/completed/` | Finished plans, moved here unchanged. Seeded with `.gitkeep`. | `seeded` | Same. | yes | CLI (move) |
| `docs/decisions/` | Decision records (section 12.9). Seeded with `.gitkeep`. | `seeded` | `NNNN-title-with-dashes.md`. | yes | agent, human |

**Parent folder (multi-project case only)**

| Path | Purpose | Class | Format | Git | Edited by |
|---|---|---|---|---|---|
| `.harness-workspace.json` | Workspace registry (section 13.4). Optional. The only file the harness ever writes in a parent folder. | not in any manifest | JSON, `workspace.schema.json`. | not applicable | CLI |

### 3.3 Layout rules

1. The installer MUST NOT write any path that is not in the tables above.
2. The installer MUST NOT write under `~/.codex`, `~/.claude`, `~/.gemini`, `~/.agents` or any other location outside the project root, except `.harness-workspace.json` in the parent folder when the human asks for it.
3. Mutable state MUST live only under `.harness/state/` and `.harness/local/`, never under `.codex/`, `.agents/` or `.claude/`. (D. Reason: (S) Codex documents `.git`, `.codex`, `.agents` and `.aws` as read-only under the default sandbox, [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security); a second page says only "some environments keep" them read-only, [Codex advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced). The conflict is Q5; the design assumes they are protected.)
4. The installed output MUST NOT contain symlinks or junctions. (D. Reason: (S) "if you or anyone who clones the repository works on Windows, use the `@AGENTS.md` import instead", [Claude Code memory](https://code.claude.com/docs/en/memory).)
5. The harness MUST NOT ship `AGENTS.override.md`, `AGENTS.local.md`, `CLAUDE.local.md`, `GEMINI.md`, `.agents/rules/`, `.agents/hooks.json`, `.codex/config.toml`, `.codex/rules/`, `.codex/agents/`, `.claude/agents/`, `.mcp.json`, per-tool command files, or anything under `.gemini/skills/`. (D. Reasons: (S) `AGENTS.override.md` replaces `AGENTS.md` in its directory, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md); (S) Antigravity rule files without a valid `trigger` are silently discarded, [Antigravity rules](https://antigravity.google/docs/rules/), and its hook exit-code and trust rules are `UNVERIFIED` (Q7); (S) custom prompts and commands are deprecated in favour of skills, [Codex custom prompts](https://learn.chatgpt.com/docs/custom-prompts), [Claude Code skills](https://code.claude.com/docs/en/skills). Subagent files, MCP config and plugin packaging are cut from version 1 to keep the footprint small.)
6. Budget: version 1 MUST install at most 60 files outside `.harness/local/` with all components enabled, and MUST add at most 12 always-loaded lines (the `core` block). (D.)

## 4. Managed blocks

Semantics follow (S) [Ansible blockinfile](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/blockinfile_module.html): single-line markers, replace only the text between them, distinct markers for distinct blocks.

1. Markdown files use HTML-comment markers, each alone on its line:

   ```text
   <!-- HARNESS:BEGIN id=core -->
   ...block body...
   <!-- HARNESS:END id=core -->
   ```

2. `.gitignore` and `.gitattributes` use hash markers:

   ```text
   # HARNESS:BEGIN id=gitignore
   .harness/local/
   # HARNESS:END id=gitignore
   ```

3. Block IDs in version 1: `core` (in `AGENTS.md`), `claude-import` (in an existing `CLAUDE.md`), `gitignore`, `gitattributes`.
4. A file MUST contain at most one block per ID. The installer MUST stop if it finds a begin marker without its end marker, an end without a begin, or the same ID twice.
5. A new block is appended at the end of the file, after one blank line. Exception: `claude-import` is inserted at the top of an existing `CLAUDE.md`, followed by one blank line. Removing a block also removes the blank line the installer added, so that install followed by uninstall leaves the file byte-identical.
6. Markers carry no version. The block's version and the SHA-256 of its body are recorded in the manifest, so an edited marker cannot change what the installer believes. (D.)
7. The body of the `gitattributes` block MUST be path-scoped. The installer MUST NOT add `* text=auto` or any rule that matches project files. (D. Reason: (S) with `text` set and no `eol`, Git's default on Windows is CRLF, and introducing attributes calls for renormalisation, [gitattributes](https://git-scm.com/docs/gitattributes).) The body is:

   ```text
   .harness/** text eol=lf
   .agents/skills/hx-*/** text eol=lf
   .claude/skills/hx-*/** text eol=lf
   .harness/state/progress/history.md merge=union
   ```

   `merge=union` is a Git attribute named in the research notes as one option for append-only files; its use here is (D) and `UNVERIFIED` by execution (T9).
8. `UNVERIFIED` (Q9): (S) Claude Code strips block-level HTML comments from `CLAUDE.md` files before injection, [Claude Code memory](https://code.claude.com/docs/en/memory); whether it does so for an imported or natively read `AGENTS.md` is not documented. Codex and Antigravity are expected to see the markers as literal text. The block body MUST therefore read correctly with the marker lines visible.

## 5. Instruction files

### 5.1 The `core` block

The block body is the same in every project except for the paths, which are rendered from `profile.json` `paths`:

```markdown
<!-- HARNESS:BEGIN id=core -->
## Harness
This project uses an agent harness in `.harness/`. Do not hand-edit `.harness/bin/`, `.harness/schemas/`, `.harness/manifest.json` or `.harness/state/*.json`.
- Session start: run `node .harness/bin/harness.mjs status`, then use the `hx-session-start` skill.
- Build, test and lint commands: `.harness/profile.json`.
- Before saying work is done: run `node .harness/bin/harness.mjs verify` and report the command and its last line.
- Plans: `docs/exec-plans/active/`. Features: `node .harness/bin/harness.mjs feature list`.
- Rules: `.harness/guide/conventions.md`, then `docs/conventions.md`.
- Session end: use the `hx-session-end` skill.
<!-- HARNESS:END id=core -->
```

The block is a pointer list, not prose. It MUST NOT contain a description of the project, its architecture or its file layout. (D. Reasons: (S) "give Codex a map, not a 1,000-page instruction manual", [Harness engineering](https://openai.com/index/harness-engineering/); (S) repository overviews in context files did not help in the one controlled study, [arXiv 2602.11988](https://arxiv.org/abs/2602.11988), with the caveats in Q17.)

### 5.2 `AGENTS.md` when the installer creates it

Only when no `AGENTS.md` exists. The file is the outline below; headings other than the block are placeholders for the project to fill, and the installer MUST NOT invent content for them. (D. Reason: (S) "Do not invent standards merely to fill the constitution template", [Spec Kit existing projects](https://github.com/github/spec-kit/blob/main/docs/how-to/existing-projects.md).)

```markdown
# Agent instructions

## Commands
<!-- Filled from .harness/profile.json once a human has confirmed the commands. -->

## Conventions that differ from the defaults
<!-- Only rules an agent could not infer from the code. -->

## Hard constraints
<!-- Things that must never happen. Prefer a check over a sentence. -->

<!-- HARNESS:BEGIN id=core -->
...
<!-- HARNESS:END id=core -->
```

When `AGENTS.md` already exists, the installer inserts only the block and MUST NOT change any other byte of the file.

### 5.3 Size budget

Sourced limits: (S) "roughly 100 lines", [Harness engineering](https://openai.com/index/harness-engineering/); (S) "target under 200 lines per CLAUDE.md file", [Claude Code memory](https://code.claude.com/docs/en/memory); (S) Codex stops adding files at 32 KiB combined (`project_doc_max_bytes`), [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md); (S) Antigravity truncates a rule file above 24,000 bytes, [Antigravity rules](https://antigravity.google/docs/rules/).

Derived rule (D), enforced by the verify check `budget.agents-md`:

| Measure of root `AGENTS.md` | Default (`policy` key) | Result |
|---|---|---|
| Lines above target | 100 (`agents_md_target_lines`) | `warn` |
| Lines above maximum | 200 (`agents_md_max_lines`) | `fail` |
| Bytes above warning level | 16,384 (`agents_md_warn_bytes`) | `warn` |
| Bytes above maximum | 24,000 (`agents_md_max_bytes`) | `fail` |

Ratchet: if the file was already over a maximum when the baseline was captured, the check fails only when the file grows beyond the baseline value; it reports `baseline-red` otherwise. An oversized file that predates the harness MUST NOT turn the project red.

### 5.4 Files the harness refuses to work around silently

Found at preflight, each MUST appear in the plan and stop the install until the human decides (stop conditions are in the SOPs):

| Finding | Why it matters |
|---|---|
| `AGENTS.override.md` in the project root | (S) Codex takes at most one file per directory and checks `AGENTS.override.md` first, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md); the `core` block would never load (design inference). |
| `CLAUDE.md` exists without an `@AGENTS.md` import, and `adapter-claude` was requested | (S) with a `CLAUDE.md` present Claude Code reads "Your `CLAUDE.md` files only", [Claude Code memory](https://code.claude.com/docs/en/memory). |
| `CLAUDE.md` is a symlink | (S) Claude's Edit and Write tools refuse to write through a symlink, [Claude Code memory](https://code.claude.com/docs/en/memory). Never written through. |
| `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` in any ancestor directory | (S) any of them in "your working directory or a directory above it" suppresses native `AGENTS.md` reading, and their content loads into every child session, [Claude Code memory](https://code.claude.com/docs/en/memory). |
| `.harness/` exists without a valid `manifest.json` | Another tool may own it. (S) One prior-art kit uses `.harness/runs/`, [codex-harness README](https://github.com/revfactory/codex-harness/blob/main/README.md). |
| A skill folder named `hx-*` that is not in the manifest | Name collision. |

## 6. Adapters

| Component | Tool | Files written | Default |
|---|---|---|---|
| `core` | all | `AGENTS.md` block, `.agents/skills/hx-*`, `.harness/**`, `.gitignore` and `.gitattributes` blocks, docs skeleton | always |
| (none needed) | Antigravity CLI | none: (S) it reads root `AGENTS.md` and `.agents/skills/` in place, [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/) | declared in `adapters` so `doctor` applies its limits |
| `adapter-claude` | Claude Code | `CLAUDE.md` (new stub or `claude-import` block), `.claude/skills/hx-*` copies | chosen by the human |
| `adapter-gemini-legacy` | Gemini CLI | `.gemini/settings.json` key `/context/fileName` | off; only on request |
| `hooks-codex` | Codex | `.codex/hooks.json` entries (section 8) | off; opt-in |
| `hooks-claude` | Claude Code | `.claude/settings.json` `hooks` entries and `permissions.deny` entries (section 8) | off; opt-in; needs `adapter-claude` |

Rules:

1. `adapter-claude` MUST use the import stub, not reliance on native `AGENTS.md` reading. (S) The documented bridge is "an `@AGENTS.md` import in a `CLAUDE.md` next to it"; native reading needs v2.1.277 or later and is unavailable in some sessions, [Claude Code memory](https://code.claude.com/docs/en/memory).
2. `adapter-claude` MUST write real copies of the skills. Whether Claude Code reads `.agents/skills/` is `UNVERIFIED` (Q2); (S) its documentation lists only `.claude/skills/` and `~/.claude/skills/`, [Claude Code skills](https://code.claude.com/docs/en/skills). If T3 shows it does read `.agents/skills/`, the copies are dropped in a later version.
3. `adapter-gemini-legacy` MUST set `context.fileName` to a list that contains both names, `["AGENTS.md", "GEMINI.md"]`, merged with any names already present. (D. Reason: two official examples conflict on whether the key adds to or replaces `GEMINI.md`, [Gemini CLI GEMINI.md](https://geminicli.com/docs/cli/gemini-md/) and [agents.md](https://agents.md/); the list is correct under both readings. Q8.)
4. Skills MUST be written to `.agents/skills/` for Codex. (S) Codex documents only `.agents/skills` locations, [Codex skills](https://learn.chatgpt.com/docs/build-skills). Whether `.codex/skills` still works is `UNVERIFIED` (Q3); the installer reports an existing `.codex/skills/` folder and does not touch it.
5. Key-level merges MUST follow this procedure: parse the existing file; if it does not parse, stop and never repair it; add only the harness values, skipping any that are already present; write to a temporary file in the same folder and rename it over the target; parse the result; record the exact inserted values in the manifest. (D. Reason: (S) Claude Code settings are strict JSON and a file with a syntax error is skipped, [Claude Code settings](https://code.claude.com/docs/en/settings).)
6. `hooks-codex` requires the project to be a Git repository, because its command line calls `git rev-parse --show-toplevel`. The installer MUST refuse it in a folder without Git.
7. If the Codex project layer already declares hooks inline under `[hooks]` in `.codex/config.toml`, `hooks-codex` MUST NOT be installed automatically; the installer stops and shows the entries for the human to add. (D. Reason: (S) Codex warns when one layer has both forms and says "Prefer one format per layer", [Codex hooks](https://learn.chatgpt.com/docs/hooks); the harness has no format-preserving TOML editor.)

## 7. Skills

### 7.1 Format rules

1. Each skill is a folder `hx-<name>/` holding one `SKILL.md`. (S) `name` must be 1 to 64 lowercase letters, digits and hyphens and "Must match the parent directory name"; `description` is 1 to 1024 characters, [Agent Skills specification](https://agentskills.io/specification).
2. Front matter MUST contain only `name` and `description`. (D. Reason: tolerance of Claude-only fields by other tools is `UNVERIFIED`.)
3. The `description` value MUST be double-quoted. (S) Unquoted values containing colons break strict YAML parsers, [Adding skills support](https://agentskills.io/client-implementation/adding-skills-support.md).
4. The description MUST say what the skill does and when to use it, with the trigger first. (S) [Codex skills](https://learn.chatgpt.com/docs/build-skills).
5. A body MUST be under 200 lines (the standard recommends under 500, (S) [Agent Skills specification](https://agentskills.io/specification); the lower limit is (D)).
6. Bodies MUST name actions and harness commands, never a tool-specific tool name such as `Bash` or `apply_patch`. (S) Skills "never name a specific tool", [Superpowers porting guide](https://github.com/obra/superpowers/blob/main/docs/porting-to-a-new-harness.md).
7. Skills MUST NOT include `scripts/` folders in version 1; they call the CLI instead. (D.)
8. The prefix is `hx-`. (D; recommended, needs user confirmation. Reason: (S) Codex does not merge same-named skills and in Claude Code a personal skill beats a project skill of the same name, [Codex skills](https://learn.chatgpt.com/docs/build-skills), [Claude Code skills](https://code.claude.com/docs/en/skills); the prefix `harness-` is already used by another kit's skills, [claude-code-harness README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md).)

### 7.2 Skills shipped

| Name | Purpose | Trigger (start of the description) |
|---|---|---|
| `hx-session-start` | Orient: read `current.md`, the hand-off note, the active plan and recent Git history; run fast verify; pick one unit of work. | "Use at the start of every work session and after a context compaction or reset." |
| `hx-plan` | Choose the quick or full lane, create or update the plan, add features with acceptance statements. | "Use before starting any change that needs more than one step, and whenever the plan no longer matches the work." |
| `hx-verify` | Run verify, read failures, fix or record them, mark a feature verified with evidence. | "Use before claiming that any work is done, fixed or passing, and before marking a feature verified." |
| `hx-review` | Review a diff against its plan and acceptance statements in a fresh context; report correctness gaps only. | "Use when a change is ready for an independent review, or when asked to review a diff or plan." |
| `hx-docs` | Add or update a document with front matter, record a decision, rebuild the docs index, fix stale entries. | "Use when adding, moving or updating documentation, or when recording a decision." |
| `hx-session-end` | Update the plan and `current.md`, append to history, write the hand-off note, commit, leave a clean tree. | "Use before ending a work session, before a long pause, and when context is nearly full." |

Installation is not a skill: it is done from the package with the SOPs.

## 8. Hooks

### 8.1 Hook-free baseline (always installed)

The harness MUST work fully with no hook installed. The baseline is:

1. The `core` block tells the agent to run `status` at session start and `verify` before claiming completion.
2. Skills carry the procedures.
3. The CLI is the only writer of `features.json`, `baseline.json` and the events log, so evidence does not depend on the agent's account of what it did.
4. The human, or CI where the project has it, runs `verify --full` as the final check.

(D. Reason: (S) Codex calls tool hooks "a useful guardrail, not a complete enforcement boundary" and skips untrusted hooks, [Codex hooks](https://learn.chatgpt.com/docs/hooks).)

The installer MUST NOT install Git hooks or CI workflow files in version 1. `.harness/README.md` gives the one line to add to an existing pre-commit hook or CI job. (D: existing hook managers and CI systems vary too much to edit safely; Q15.)

### 8.2 Mapping

| Purpose | Codex event | Claude Code event | CLI call | Blocking | On hook failure |
|---|---|---|---|---|---|
| Inject the current-state digest | `SessionStart`, matcher `startup\|resume\|clear\|compact` | `SessionStart`, same matcher | `hook session-start` | no | fail open |
| Guard protected paths | not shipped (T6) | `PreToolUse`, matcher `Edit\|Write` | `hook pre-tool-use` | yes, exit 2 | fail open |
| Stop gate | `Stop` | `Stop` | `hook stop` | yes, exit 2 | fail open |

Not shipped in version 1, with reasons (D):

- `PreToolUse` for Codex: the path fields of its `apply_patch` input are not documented in the notes (T6). Protected paths are still checked by verify.
- `PostToolUse` format or lint hooks: project-specific; a project adds its own.
- `PreCompact`: a script cannot make the model save state. Compaction is handled by `SessionStart` with source `compact`, which re-injects the digest and logs a `compaction` event.
- `SessionEnd`: (S) it defaults to 1 second in Codex and a shared 1.5 seconds in Claude Code, [Codex hooks](https://learn.chatgpt.com/docs/hooks), [Claude Code hooks](https://code.claude.com/docs/en/hooks).
- Antigravity hooks (`.agents/hooks.json`) and legacy Gemini CLI hooks: exit-code semantics and trust rules for Antigravity are `UNVERIFIED` (Q7); the Gemini adapter is kept to one settings key.

### 8.3 Contract shared by all harness hooks

Sourced basis: (S) handlers receive JSON on stdin with `session_id`, `transcript_path`, `cwd` and `hook_event_name`; exit 0 is success; exit 2 blocks with the reason on stderr for `PreToolUse` and `Stop`, in both tools, [Codex hooks](https://learn.chatgpt.com/docs/hooks), [Claude Code hooks](https://code.claude.com/docs/en/hooks). The decision keyword differs between tools, so exit code 2 is the only blocking contract used.

1. A harness hook MUST read stdin as JSON and MUST tolerate missing or unknown fields.
2. To block, it MUST exit 2 and write one reason, at most 600 characters, to stderr. It MUST NOT use tool-specific decision fields.
3. To allow, it MUST exit 0. `hook stop` and `hook pre-tool-use` MUST then print nothing on stdout. (S) Codex treats exit 0 with no output as success and rejects plain text on stdout for `Stop`, [Codex hooks](https://learn.chatgpt.com/docs/hooks).
4. `hook session-start` prints one JSON object, `{"hookSpecificOutput": {"additionalContext": "<digest>"}}`, with the digest capped at 8,000 characters. (S) Limits are 10,000 characters in Claude Code and 2,500 tokens by default in Codex, [Claude Code hooks](https://code.claude.com/docs/en/hooks), [Codex hooks](https://learn.chatgpt.com/docs/hooks). The exact accepted output shape per tool is `UNVERIFIED` (T5).
5. Any internal error (missing file, parse failure, timeout) MUST end in exit 0 plus a `hook.error` event. A harness hook MUST NOT exit with any code other than 0 or 2. (D. Reason: Codex behaviour for other codes is `UNVERIFIED` (Q6); (S) in Claude Code other codes are non-blocking, [Claude Code hooks](https://code.claude.com/docs/en/hooks).)
6. Hooks MUST NOT use the network and MUST NOT read `.env` files or key files. (D, following (S) "Skip sensitive files", [Claude Code hooks](https://code.claude.com/docs/en/hooks).)
7. `hook pre-tool-use` blocks an edit when its target path is a file the manifest records as `owned`, is `.harness/manifest.json`, matches `.harness/state/*.json`, or matches `profile.json` `protected_paths`: the same set that `guard.protected` and `state.features` check afterwards. It allows everything else, including `.harness/profile.json`, whose protected fields only `verify` can judge.
8. Hooks locate the project root themselves by walking up from `cwd` to the nearest `.harness/manifest.json`. (S) Codex runs hooks with the session `cwd` as working directory, [Codex hooks](https://learn.chatgpt.com/docs/hooks).
9. Every hook entry MUST set an explicit `timeout`. (S) Both tools default to 600 seconds.

### 8.4 Stop gate

Behaviour of `hook stop`:

1. If `policy.stop_gate.mode` is `off`: exit 0.
2. Run `verify --fast`.
3. If verify passes, or its result is `error` (exit code 3): exit 0.
4. If verify fails and mode is `advisory`: write a `gate.released` event with reason `advisory`; exit 0.
5. If verify fails and mode is `block`: read the consecutive-block count for this `session_id` from `.harness/local/gate.json`. If the count is below `max_consecutive_blocks` (default 3), add one, write `gate.blocked`, and exit 2 with the first failing check's `ERROR` line and the instruction "Fix this, or record it as a blocker in `.harness/state/progress/current.md` and stop." Otherwise reset the count, write `gate.released` with reason `max-blocks`, and exit 0.
6. The count resets whenever a fast verify passes.

`max_consecutive_blocks` MUST be between 1 and 7. (S) Claude Code overrides a blocking `Stop` hook after eight consecutive continuations, [Claude Code hooks](https://code.claude.com/docs/en/hooks); whether Codex has a cap is `UNVERIFIED` (Q6). (S) Both tools pass `stop_hook_active`; the harness counts in its own file so it does not depend on per-tool semantics. Default mode is `block`. (D; recommended, needs user confirmation; Q13.)

### 8.5 Literal hook entries

Codex, merged into `.codex/hooks.json` under `/hooks/SessionStart` and `/hooks/Stop`:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "startup|resume|clear|compact",
        "hooks": [
          {
            "type": "command",
            "command": "node \"$(git rev-parse --show-toplevel)/.harness/bin/harness.mjs\" hook session-start --tool codex",
            "commandWindows": "node \"$(git rev-parse --show-toplevel)/.harness/bin/harness.mjs\" hook session-start --tool codex",
            "timeout": 10,
            "statusMessage": "Harness: loading current state"
          }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "node \"$(git rev-parse --show-toplevel)/.harness/bin/harness.mjs\" hook stop --tool codex",
            "commandWindows": "node \"$(git rev-parse --show-toplevel)/.harness/bin/harness.mjs\" hook stop --tool codex",
            "timeout": 150,
            "statusMessage": "Harness: fast verify"
          }
        ]
      }
    ]
  }
}
```

The `$(git rev-parse --show-toplevel)` form is taken from the inline example in (S) [Codex advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced). The same string is valid in POSIX shells and in PowerShell. Which shell Codex uses for `command` on Windows is `UNVERIFIED` (Q6); if it is `cmd.exe`, `commandWindows` must change (T4).

Claude Code, merged into `.claude/settings.json` under `/hooks/SessionStart`, `/hooks/PreToolUse`, `/hooks/Stop` and `/permissions/deny`:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "matcher": "startup|resume|clear|compact",
        "hooks": [
          { "type": "command", "command": "node", "args": ["${CLAUDE_PROJECT_DIR}/.harness/bin/harness.mjs", "hook", "session-start", "--tool", "claude"], "timeout": 10 }
        ]
      }
    ],
    "PreToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          { "type": "command", "command": "node", "args": ["${CLAUDE_PROJECT_DIR}/.harness/bin/harness.mjs", "hook", "pre-tool-use", "--tool", "claude"], "timeout": 5 }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          { "type": "command", "command": "node", "args": ["${CLAUDE_PROJECT_DIR}/.harness/bin/harness.mjs", "hook", "stop", "--tool", "claude"], "timeout": 150 }
        ]
      }
    ]
  },
  "permissions": {
    "deny": [
      "Edit(/.harness/bin/**)",
      "Edit(/.harness/schemas/**)",
      "Edit(/.harness/manifest.json)",
      "Edit(/.harness/state/*.json)"
    ]
  }
}
```

(S) Exec form with `args` is the documented way to avoid quoting problems, and `${CLAUDE_PROJECT_DIR}` is the documented placeholder, [Claude Code hooks](https://code.claude.com/docs/en/hooks). (S) `deny` rules apply without waiting for the trust dialog, and `Edit(...)` is the rule form for file edits, [Claude Code settings](https://code.claude.com/docs/en/settings), [Claude Code permissions](https://code.claude.com/docs/en/permissions). Whether a leading `/` resolves from the project root for a project settings file is `UNVERIFIED` (T7).

Stability rule: hook command strings MUST NOT change between harness versions unless the changelog says so under a "Hooks" heading. (D. Reason: (S) Codex ties trust to each hook's hash and skips a changed hook until it is trusted again, [Codex hooks](https://learn.chatgpt.com/docs/hooks).) All hook logic lives in the CLI so that the strings can stay fixed. Whether the hash covers only the hook definition or also the script it runs is `UNVERIFIED` (T4).

## 9. Project profile

`.harness/profile.json` records what the harness needs to know about the project so that no skill, hook or instruction embeds a stack-specific command. Schema: `schemas/profile.schema.json`. No fetched source documents a profile format or a detection method; this section is (D) throughout.

### 9.1 Fields

| Field | Type | Meaning |
|---|---|---|
| `schema_version` | `1` | File format version. |
| `project.name` | string | Display name; defaults to the folder name. |
| `stacks` | string[] | Detected or declared stacks. Empty means unknown. |
| `package_manager` | string or null | For example `pnpm`. Null when unknown or not applicable. |
| `shell` | `any`, `powershell`, `bash` | The shell the commands expect. |
| `commands[]` | object[] | One entry per project command (below). |
| `paths.docs`, `plans_active`, `plans_completed`, `decisions`, `conventions` | relative paths | Where the project documents live. |
| `test_globs` | string[] | Globs matching test files. Empty disables `guard.tests`. |
| `protected_paths` | string[] | Extra globs that need an accepted change before they may be edited. |
| `policy.*` | object | Limits and gate settings (below). |

Command entry:

| Field | Allowed values | Meaning |
|---|---|---|
| `id` | `^[a-z][a-z0-9:_-]*$` | Conventional IDs: `install`, `build`, `test`, `lint`, `typecheck`, `format`, `e2e`, `run`. A project with several parts uses suffixes, for example `test:api`. |
| `cmd` | string or null | The command line. Null means unknown. |
| `cmd_windows` | string or null | Windows override. Null means use `cmd`. |
| `cwd` | relative path | Working directory; `.` is the project root. |
| `tier` | `fast`, `full`, `off` | Which verify tier runs it. `off` means verify never runs it (`install`, `run`, `format`). |
| `source` | `user`, `ci`, `task-runner`, `default`, `unknown` | Where the command came from. |
| `confirmed` | boolean | True once a human has confirmed it. |
| `timeout_sec` | 1 to 7200 | Per-command timeout. |
| `count_regex` | string or null | Optional pattern whose first capture group is the failure count in the output. |

Policy defaults:

| Key | Default | Basis |
|---|---|---|
| `agents_md_target_lines` / `agents_md_max_lines` | 100 / 200 | Section 5.3 |
| `agents_md_warn_bytes` / `agents_md_max_bytes` | 16384 / 24000 | Section 5.3 |
| `current_max_lines` | 100 | (S) "Keep STATE.md under 100 lines", [GSD state template](https://raw.githubusercontent.com/gsd-build/get-shit-done/HEAD/get-shit-done/templates/state.md) |
| `history_rotate_lines` | 500 | (D) |
| `docs_freshness_days` | 180 | (D), loosely after (S) the advice to revisit an architecture document a couple of times a year, [ARCHITECTURE.md essay](https://matklad.github.io/2021/02/06/ARCHITECTURE.md.html) |
| `events_retain_days` | 30 | (D); the only sourced retention figure is 7 days for a different system, [beads events journal](https://raw.githubusercontent.com/steveyegge/beads/HEAD/docs/reference/events-journal.md) |
| `stop_gate.mode` / `max_consecutive_blocks` | `block` / 3 | Section 8.4 |

### 9.2 Detection and confirmation

1. Detection MUST only read files. It MUST NOT run a package manager, a build or a test during detection.
2. Command discovery order: an explicit human answer; CI configuration files; task-runner targets (`Makefile`, `justfile`, `package.json` scripts and similar); an ecosystem default.
3. Every detected command MUST be written with `confirmed: false` unless the human named its ID in `--confirm-commands`. `source` records where a command came from and never confers confirmation. Verify and baseline capture MUST treat an unconfirmed command as `skip` with a warning and MUST NOT run it. After install, a human confirms a command by setting `confirmed: true`.
4. Unknown is a valid state. In an empty folder every `cmd` is null and `stacks` is empty; `doctor` reports `profile incomplete` as a warning, not a failure.
5. The profile is `seeded`: after install only a human, or an agent acting on a human's explicit instruction, edits it. A change to `commands` or `policy` is a protected change (section 11.4).

### 9.3 Example

<!-- example: profile.schema.json -->
```json
{
  "schema_version": 1,
  "project": { "name": "example-app" },
  "stacks": ["node"],
  "package_manager": "pnpm",
  "shell": "any",
  "commands": [
    { "id": "install", "cmd": "pnpm install", "cmd_windows": null, "cwd": ".", "tier": "off", "source": "task-runner", "confirmed": true, "timeout_sec": 600, "count_regex": null },
    { "id": "lint", "cmd": "pnpm lint", "cmd_windows": null, "cwd": ".", "tier": "fast", "source": "ci", "confirmed": true, "timeout_sec": 60, "count_regex": null },
    { "id": "typecheck", "cmd": "pnpm tsc --noEmit", "cmd_windows": null, "cwd": ".", "tier": "fast", "source": "ci", "confirmed": true, "timeout_sec": 60, "count_regex": null },
    { "id": "test", "cmd": "pnpm test", "cmd_windows": null, "cwd": ".", "tier": "full", "source": "ci", "confirmed": true, "timeout_sec": 900, "count_regex": "([0-9]+) failed" },
    { "id": "e2e", "cmd": null, "cmd_windows": null, "cwd": ".", "tier": "off", "source": "unknown", "confirmed": false, "timeout_sec": 1800, "count_regex": null }
  ],
  "paths": {
    "docs": "docs",
    "plans_active": "docs/exec-plans/active",
    "plans_completed": "docs/exec-plans/completed",
    "decisions": "docs/decisions",
    "conventions": "docs/conventions.md"
  },
  "test_globs": ["src/**/*.test.ts", "tests/**"],
  "protected_paths": [".github/workflows/**"],
  "policy": {
    "agents_md_target_lines": 100,
    "agents_md_max_lines": 200,
    "agents_md_warn_bytes": 16384,
    "agents_md_max_bytes": 24000,
    "current_max_lines": 100,
    "history_rotate_lines": 500,
    "docs_freshness_days": 180,
    "events_retain_days": 30,
    "stop_gate": { "mode": "block", "max_consecutive_blocks": 3 }
  }
}
```

## 10. CLI command surface

This is the intended interface. Nothing is built. Every command accepts `--target <dir>` (default: the nearest ancestor of the current directory that holds `.harness/manifest.json`, else the current directory) and `--json` where it reports.

| Command | Runs from | Changes files | Purpose |
|---|---|---|---|
| `self-check` | package | no | Compare every package file with `MANIFEST.sha256`. |
| `preflight` | package | no | Classify the scenario, inventory collisions and ancestors, detect an existing harness. |
| `install --adapters <list> [--components <list>] [--confirm-commands <ids>] [--git-init] --dry-run` | package | no | Produce the plan and print its `plan_hash`. |
| `install ... --apply --plan-hash <hash>` | package | yes | Apply exactly the plan with that hash; otherwise stop. |
| `upgrade --dry-run` / `upgrade --apply --plan-hash <hash> [--keep <path>] [--take <path>]` | package | yes on apply | Three-way upgrade (section 14). |
| `upgrade --show <path>` | package | no | Print the new package version of one installed file, for comparison. |
| `uninstall --dry-run` / `uninstall --apply --plan-hash <hash> [--purge]` | package or project | yes on apply | Remove what the manifest lists. |
| `rollback --backup <backup_id>` | package or project | yes | Restore files from `.harness/local/backups/`. For Git targets rollback is a Git operation (SOP-05). |
| `workspace scan --parent <dir> [--write]` | package | only with `--write` | List child projects; with `--write`, rebuild `.harness-workspace.json`. |
| `doctor` | project or package | no, not even under `.harness/local/` | Check the installation (`VERIFICATION.md` section 9). |
| `status` | project | only ignored files: consumes the hand-off note, prunes old events and run folders, logs `session.start` | Print the current-state digest. |
| `verify [--fast\|--full] [--base <git-ref>]` | project | writes evidence and events | Section 11. |
| `baseline capture` / `baseline show` | project | `baseline.json` | Section 11.5. |
| `accept <finding_id> --reason <text> [--decision <path>]` | project | `baseline.json` | Accept one protected change (section 11.4). Human-initiated only. |
| `feature add` / `feature set <id> <status>` / `feature list` | project | `features.json` | Section 12.2. |
| `plan new --lane <quick\|full> --title <text>` / `plan complete <id>` / `plan abandon <id>` / `plan list` | project | plan files | Section 12.3. |
| `docs index [--check]` | project | `docs-index.json` | Section 12.8. |
| `component list` / `component ack <id> <step>` | project | `registry.json` (ack only) | Section 12.1. |
| `component enable <id> --dry-run` / `--apply --plan-hash <hash>` | package | yes on apply | Add one component's files; same plan, approval and manifest rules as `install`. |
| `component disable <id> --dry-run` / `--apply --plan-hash <hash>` | package or project | yes on apply | Remove one component's files; same rules as `uninstall`. |
| `session end --summary <text>` | project | history, events | Append a history entry; rotate if needed. |
| `hook <session-start\|pre-tool-use\|stop> --tool <codex\|claude>` | project | events, `gate.json` | Section 8. |

Rules:

1. The installed copy of the CLI MUST support every command except `install`, `upgrade` and `component enable`, which need the package payload.
2. Exit codes for all commands except `verify` and `hook`: 0 success, 1 the command found a problem (failed check, stop condition), 3 the command could not run (bad arguments, unreadable input, unsupported Node.js).
3. `--dry-run` MUST write nothing, not even under `.harness/local/`.
4. `--apply` MUST refuse to run without the `plan_hash` printed by a dry run on the same inputs, and MUST stop if the plan it would now produce has a different hash. This binds the human's approval to the exact plan. (D.)
5. Output MUST be plain text, one finding per line, at most 200 lines; `--json` prints one JSON document on stdout and nothing else.
6. Installer options: `--adapters` is a comma-separated list from `codex`, `claude`, `antigravity`, `gemini-legacy`. `--components` adds the opt-in components `hooks-codex` and `hooks-claude`; `core` is implied, and `adapter-claude` and `adapter-gemini-legacy` follow from `--adapters`. `--confirm-commands` lists the detected command IDs the human has confirmed (or `none`); only these are written with `confirmed: true` and run for the baseline. `--git-init` allows the plan to start with `git init`. The same options MUST be given to the dry run and to the apply, or the plan hash will not match.
7. `preflight` reports one of four situations: `existing-project`, `empty-folder`, `multi-project-parent`, `already-installed`. A child installed from a parent is recorded in its manifest as `multi-project-child`.

## 11. Verify command contract

Sourced basis: (S) "Give Claude something it can run that comes back pass or fail", [Claude Code best practices](https://code.claude.com/docs/en/best-practices); (S) "The test harness should not print thousands of useless bytes" and errors should "write ERROR and put the reason on the same line", with a default fast option, [Building a C compiler](https://www.anthropic.com/engineering/building-c-compiler). A single verify entry point is not named by any source; it is (D).

### 11.1 Inputs

- `--fast` (default) or `--full`.
- `--base <git-ref>`: the commit protected-change checks compare against. Default `HEAD`. CI passes the merge base.
- `--json`: print the summary document instead of text.
- Reads `profile.json`, `baseline.json`, `manifest.json`, the state files and the working tree. Needs no network and no agent.

### 11.2 Checks

Built-in checks:

| ID | Tier | Fails when |
|---|---|---|
| `state.schema` | fast | A state JSON file or a front-matter block does not validate against its schema. |
| `state.features` | fast | Compared with the base, an existing feature's `id`, `title`, `priority`, `acceptance`, `spec` or `depends_on` changed; a feature was removed; an item was removed from `tests`; or a feature has status `verified` without an evidence stamp. Changes to `status`, `plan`, `verified`, `updated_at`, additions to `tests`, and new features are allowed. Status transitions are not checked here; `feature set` enforces them when it writes. |
| `guard.protected` | fast | The working tree changes, relative to the base, an `owned` file (hash differs from the manifest), `baseline.json` in a loosening direction, `commands`, `test_globs` or `policy` in `profile.json`, or a path matching `protected_paths`, and no matching entry exists in `accepted_changes`. |
| `budget.agents-md` | fast | Section 5.3. |
| `budget.progress` | fast | `current.md` is longer than `policy.current_max_lines`. |
| `plans.consistency` | full | A feature with status `in_progress` has no plan in the active folder; a plan's front matter is invalid; a plan with status `completed` or `abandoned` is still in the active folder. |
| `docs.index` | full | `docs-index.json` is not what `docs index` would generate; an indexed path does not exist; a relative link between indexed documents does not resolve. Stale `last_reviewed` dates give `warn`. |
| `guard.tests` | full | Never fails in version 1: reports `warn` when a file matching `test_globs` was deleted relative to the base. Detection of skip markers and lowered thresholds is left to a later version (T10). |

Project commands: every `commands[]` entry whose `tier` is `fast` runs in both tiers; entries with `tier` `full` run only with `--full`. Entries with `cmd` null or `confirmed` false are reported as `skip`.

### 11.3 Results, exit codes and output

Check results: `pass`, `fail`, `warn`, `skip`, `baseline-red` (failing, but already failing at baseline), `error` (the check could not run).

| Exit code | Meaning |
|---|---|
| 0 | No check has result `fail`. Warnings, skips and `baseline-red` results do not fail the run. |
| 1 | At least one check has result `fail`. |
| 3 | Verify could not run: unreadable or invalid profile, unsupported Node.js, not a harness project. Callers MUST NOT treat 3 as a pass or as a block. |

Exit code 2 is never returned by `verify`; it is reserved for `hook` (section 8.3).

Text output rules:

1. One line per check, in this form:

   ```text
   PASS state.schema 41ms
   WARN budget.agents-md: AGENTS.md has 131 lines, target 100 | fix: move detail into docs/ and link it
   ERROR lint: exit 1, 3 problems | fix: run `pnpm lint` and correct the reported lines | log: .harness/local/verify/V-20261211T101500Z-k3p9/lint.log
   VERIFY fast fail checks=7 failed=1 warn=1 skip=0 duration=18s run=V-20261211T101500Z-k3p9
   ```

2. Every `ERROR` and `WARN` line MUST carry the reason and a `fix:` remediation on the same line. (D, after (S) lint messages written "to inject remediation instructions into agent context", [Harness engineering](https://openai.com/index/harness-engineering/).)
3. After the line of a failed command, verify prints at most the last 40 lines of that command's output. Full output goes to the log file only.
4. The last line is always the `VERIFY` summary line. Agents quote it as evidence.
5. The fast tier MUST stop starting new commands after 120 seconds in total and report the rest as `skip` with reason `fast-budget`. (D.)

### 11.4 Protected changes and acceptance

A protected change is one that could make a check pass without the work being right. `guard.protected` and `state.features` report each as a finding with an ID of the form `<check>:<path>` and a fingerprint, the SHA-256 of the finding ID plus the SHA-256 of the new content.

A finding stops failing when `accepted_changes` in `baseline.json` holds an entry with the same `finding_id` and `fingerprint`. `accept` writes that entry and a `change.accepted` event. `--decision` SHOULD name a decision record when the change is durable (for example removing a feature or replacing the test command).

Agents MUST NOT run `accept` unless a human asked for that specific acceptance in the current conversation. This rule is advisory: the CLI cannot tell who runs it. The backstops are code review of `baseline.json` and CI. (D. No primary source describes this gate; it mechanises (S) "YOU CAN ONLY MODIFY ONE FIELD", [coding_prompt.md](https://raw.githubusercontent.com/anthropics/claude-quickstarts/HEAD/autonomous-coding/prompts/coding_prompt.md), and (S) "The assistant must not rewrite protected settings to pass its own check", [claude-code-harness README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md).)

### 11.5 Brownfield baseline

No primary source describes baseline capture for agent harnesses; this is (D) and needs a prototype.

1. `baseline capture` runs every confirmed command with tier `fast` or `full` once, and records per command the exit code, duration, the count from `count_regex` if set, and `known_failing` = (exit code is not 0). It also records the `AGENTS.md` line and byte counts and the number of unmanaged documents.
2. A command with `known_failing: true` that fails again gives `baseline-red`, not `fail`, unless `count_regex` is set and the count is higher than the baseline count, which gives `fail`.
3. The first time a `known_failing` command passes, verify sets `known_failing` to false and `count` to 0. From then on a failure is a `fail`.
4. The ratchet only tightens. Setting `known_failing` back to true, raising a `count`, or raising a budget value is a protected change.
5. `baseline capture` is run once by the installer and after that only by a human request. Re-capturing replaces `results` and `budgets`, keeps `accepted_changes`, and is itself reported by `guard.protected` until accepted.
6. With no confirmed commands the baseline has empty `results`; this is valid.

Example:

<!-- example: baseline.schema.json -->
```json
{
  "schema_version": 1,
  "captured_at": "2026-12-11T09:30:00Z",
  "head": "4f2a9c1",
  "harness_version": "0.1.0",
  "results": [
    { "id": "lint", "exit_code": 0, "known_failing": false, "count": null, "duration_ms": 8200 },
    { "id": "typecheck", "exit_code": 0, "known_failing": false, "count": null, "duration_ms": 11900 },
    { "id": "test", "exit_code": 1, "known_failing": true, "count": 4, "duration_ms": 73400 }
  ],
  "budgets": { "agents_md_lines": 236, "agents_md_bytes": 9120, "unmanaged_docs": 14 },
  "accepted_changes": [
    {
      "finding_id": "guard.protected:.harness/profile.json",
      "fingerprint": "9b1c0e6f2d7a4b8c9b1c0e6f2d7a4b8c9b1c0e6f2d7a4b8c9b1c0e6f2d7a4b8c",
      "decision": "docs/decisions/0003-switch-test-runner.md",
      "reason": "Test command changed from jest to vitest at the owner's request.",
      "accepted_at": "2026-12-11T14:05:00Z"
    }
  ]
}
```

### 11.6 Evidence output

Each run writes `.harness/local/verify/<run_id>/summary.json` and one log per command, and appends a `verify.run` event. `--json` prints the same summary document. Evidence under `.harness/local/` is not committed; the committed traces of a verification are the `verified` stamp in `features.json` and the `Verify:` line of the session's history entry. `verify` itself changes no tracked file, with one exception: the first pass of a known-failing command updates `baseline.json` (section 11.5), a change the agent commits with the work. `status` reports the most recent run by reading the newest summary under `.harness/local/verify/`. Run folders older than `policy.events_retain_days` are deleted by `status`.

<!-- example: verify-summary.schema.json -->
```json
{
  "schema_version": 1,
  "run_id": "V-20261211T101500Z-k3p9",
  "tier": "fast",
  "started_at": "2026-12-11T10:15:00Z",
  "duration_ms": 18250,
  "head": "4f2a9c1",
  "tree_dirty": true,
  "result": "fail",
  "exit_code": 1,
  "checks": [
    { "id": "state.schema", "kind": "builtin", "result": "pass", "exit_code": null, "duration_ms": 41, "message": null, "remediation": null, "log": null },
    { "id": "budget.agents-md", "kind": "builtin", "result": "warn", "exit_code": null, "duration_ms": 3, "message": "AGENTS.md has 131 lines, target 100", "remediation": "move detail into docs/ and link it", "log": null },
    { "id": "lint", "kind": "command", "result": "fail", "exit_code": 1, "duration_ms": 8100, "message": "exit 1, 3 problems", "remediation": "run `pnpm lint` and correct the reported lines", "log": ".harness/local/verify/V-20261211T101500Z-k3p9/lint.log" }
  ]
}
```

## 12. State files

Common rules:

1. Every JSON state file MUST carry `schema_version` and validate against its schema. (D. Schema validation of state files is not a documented vendor practice; precedents are version stamps in GSD, Task Master and beads.)
2. JSON state files are written by the CLI with two-space indentation, keys in schema order, arrays in the order stated per file, a trailing newline and LF line endings, so that diffs are minimal.
3. Writes are atomic: temporary file in the same folder, then rename. If the rename fails (for example a file held open on Windows) the CLI retries three times and then stops with exit code 3. `UNVERIFIED`: rename-over-open-file behaviour on Windows comes from recall in the notes (T9).
4. Markdown state uses front matter in the restricted form of section 12.10.
5. Anything not on disk and committed is treated as lost. (S) "ASSUME INTERRUPTION: Your context window might be reset at any moment", [Memory tool](https://platform.claude.com/docs/en/agents-and-tools/tool-use/memory-tool).

### 12.1 Component registry: `.harness/state/registry.json`

Purpose: one place that says which harness components this project uses, the assumption each one encodes, how to remove it, and which human-only steps are still open. It exists so the harness can shrink: (S) "every component in a harness encodes an assumption about what the model can't do on its own, and those assumptions are worth stress testing", [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps).

| Field | Allowed values | Meaning |
|---|---|---|
| `schema_version` | `1` | |
| `harness_version` | SemVer | Version that last wrote the file. |
| `components[].id` | `core`, `adapter-claude`, `adapter-gemini-legacy`, `hooks-codex`, `hooks-claude` | |
| `components[].kind` | `core`, `adapter`, `hooks` | |
| `components[].tool` | `all`, `codex`, `claude`, `gemini-legacy` | |
| `components[].status` | `enabled`, `disabled` | `disabled` means its files were removed by `component disable`. |
| `components[].assumption` | text | The weakness the component compensates for. |
| `components[].removal` | text | The command that starts its removal (a dry run; applying needs the approved plan hash). |
| `components[].human_steps[]` | `id`, `description`, `done`, `done_at` | Steps only a human can do (trust, hook review). `done` is set by `component ack`. |

Lifecycle: seeded by the installer with the chosen components; `component enable` and `component disable` add or remove a component's files through the same dry-run, approval and manifest path as the installer, and `enable` needs the package; `core` cannot be disabled, only uninstalled. Changing a hook component sets its `human_steps` back to `done: false`. Ordering: by `id`. Size: no rotation; at most five entries in version 1.

<!-- example: registry.schema.json -->
```json
{
  "schema_version": 1,
  "harness_version": "0.1.0",
  "components": [
    {
      "id": "adapter-claude",
      "kind": "adapter",
      "tool": "claude",
      "status": "enabled",
      "assumption": "Claude Code does not reliably read AGENTS.md or .agents/skills without an import stub and skill copies.",
      "removal": "node .harness/bin/harness.mjs component disable adapter-claude --dry-run",
      "human_steps": [
        { "id": "trust-project", "description": "Start Claude Code in the project root and accept the workspace trust dialog.", "done": true, "done_at": "2026-12-11T10:02:00Z" }
      ]
    },
    {
      "id": "core",
      "kind": "core",
      "tool": "all",
      "status": "enabled",
      "assumption": "An agent starting a session has no memory of earlier sessions and will claim completion without running a check unless told where state and the check live.",
      "removal": "node .harness/bin/harness.mjs uninstall --dry-run",
      "human_steps": [
        { "id": "restart-agent", "description": "Restart any running agent session so it loads the new instructions.", "done": false, "done_at": null }
      ]
    },
    {
      "id": "hooks-codex",
      "kind": "hooks",
      "tool": "codex",
      "status": "enabled",
      "assumption": "Without a stop gate the agent sometimes ends a turn with failing fast checks.",
      "removal": "node .harness/bin/harness.mjs component disable hooks-codex --dry-run",
      "human_steps": [
        { "id": "trust-project", "description": "Trust the project in Codex.", "done": false, "done_at": null },
        { "id": "review-hooks", "description": "Open /hooks in Codex and review and trust each harness hook.", "done": false, "done_at": null }
      ]
    }
  ]
}
```

### 12.2 Feature registry: `.harness/state/features.json`

Purpose: the list of features with acceptance statements and a status that only moves forward on evidence. Sourced basis: (S) the feature list is JSON because the model is less likely to rewrite it, and coding agents may edit it "only by changing the status of a passes field", [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents). Stable IDs, the status set and the link fields are (D).

| Field | Allowed values | Mutable after creation | Meaning |
|---|---|---|---|
| `id` | `F-` plus 4 to 8 lowercase letters or digits | no | Allocated by `feature add` from random characters, re-drawn on collision. Not positional, so branches do not collide in practice. |
| `title` | 1 to 120 characters | no | |
| `status` | `proposed`, `planned`, `in_progress`, `implemented`, `verified`, `deferred`, `dropped` | yes, by `feature set` | |
| `priority` | 1 (highest) to 5 | no | |
| `acceptance` | one or more strings | no | Behaviour a human can check. |
| `spec.path`, `spec.requirements` | path or null; string[] | no | Link to a specification document and its requirement IDs. |
| `plan` | plan ID or null | yes, by `plan new` and `feature set` | |
| `tests` | string[] | yes (append only) | Test files or test IDs that cover the feature. |
| `depends_on` | feature IDs | no | |
| `verified` | null or `{run_id, at, head, tree_dirty}` | CLI only | Evidence stamp. |
| `created_at`, `updated_at` | UTC timestamps | CLI only | |

"Not mutable" means a change is a protected change (section 11.4), not that it is impossible.

Allowed transitions, enforced by `feature set` at the moment it writes (a diff against a base cannot see intermediate steps, so `verify` does not check them):

| From | To |
|---|---|
| `proposed` | `planned`, `deferred`, `dropped` |
| `planned` | `in_progress`, `deferred`, `dropped` |
| `in_progress` | `implemented`, `planned`, `deferred` |
| `implemented` | `verified`, `in_progress` |
| `verified` | `in_progress` (regression found) |
| `deferred` | `planned`, `dropped` |
| `dropped` | none |

Evidence rule: `feature set <id> verified` MUST run `verify --full` itself and set the status only if the exit code is 0. It then writes the stamp: the run ID, the time, the `HEAD` commit at that moment, and whether the tree had uncommitted changes (normally true, because the status change itself is not yet committed). The stamp is a record written by the CLI, not proof; the proof is that anyone, including CI, can re-run `verify --full` at the commit that contains the stamp. If no confirmed command has tier `full`, the command refuses and says so. Moving out of `verified` sets `verified` to null.

Lifecycle: seeded empty. In an existing project it stays empty until a change is planned; it grows per change. (S) "You write specs only for what you're about to change", [OpenSpec existing projects](https://github.com/Fission-AI/OpenSpec/blob/main/docs/existing-projects.md). In a new project the human may ask for the list to be enumerated up front; the harness sets no minimum. Entries are never deleted; use `dropped`. Ordering: by `id`. Size: one file; when it exceeds 300 entries `doctor` warns and suggests archiving `dropped` and long-`verified` entries by an accepted change. One file per feature was considered and rejected for version 1 as more files than a solo project needs (Q12).

<!-- example: features.schema.json -->
```json
{
  "schema_version": 1,
  "features": [
    {
      "id": "F-7k2q",
      "title": "Password reset by email",
      "status": "verified",
      "priority": 2,
      "acceptance": [
        "Given a registered email, when the user requests a reset, then a single-use link is sent.",
        "Given an expired link, when it is opened, then the user sees an error and no password changes."
      ],
      "spec": { "path": "docs/product-specs/auth.md", "requirements": ["FR-012", "FR-013"] },
      "plan": "2026-12-09-password-reset",
      "tests": ["tests/auth/reset.test.ts"],
      "depends_on": [],
      "verified": { "run_id": "V-20261211T161200Z-a81c", "at": "2026-12-11T16:13:05Z", "head": "c0ffee1", "tree_dirty": true },
      "created_at": "2026-12-09T08:00:00Z",
      "updated_at": "2026-12-11T16:13:05Z"
    },
    {
      "id": "F-m4x9",
      "title": "Export invoices as CSV",
      "status": "planned",
      "priority": 3,
      "acceptance": ["Given at least one invoice, when the user chooses Export, then a CSV file with one row per invoice downloads."],
      "spec": { "path": null, "requirements": [] },
      "plan": null,
      "tests": [],
      "depends_on": ["F-7k2q"],
      "verified": null,
      "created_at": "2026-12-11T09:00:00Z",
      "updated_at": "2026-12-11T09:00:00Z"
    }
  ]
}
```

### 12.3 Plans: `docs/exec-plans/active/*.md` and `completed/*.md`

Purpose: one living, self-contained plan per work item. Sourced basis: (S) the section names and rules below are OpenAI's ExecPlan: "Every ExecPlan must be fully self-contained", plans "must contain and maintain a `Progress` section, a `Surprises & Discoveries` section, a `Decision Log`, and an `Outcomes & Retrospective` section", and checklists are allowed only in `Progress`, [codex_exec_plans.md](https://raw.githubusercontent.com/openai/openai-cookbook/HEAD/articles/codex_exec_plans.md). The location follows (S) `docs/exec-plans/active/` and `completed/` in [Harness engineering](https://openai.com/index/harness-engineering/). OpenAI also publishes `.agent/PLANS.md` and `docs/plans.md` as plan locations; the harness picks the first as newest and most structured (D, R13). The two lanes are (D), after the "lean", "Fast Lane" and "quick" modes in the prior art.

File name: `YYYY-MM-DD-<slug>.md`, slug in lowercase letters, digits and hyphens. The plan ID is the file name without `.md`.

Front matter (`schemas/plan-frontmatter.schema.json`):

| Field | Allowed values |
|---|---|
| `id` | equals the file name stem |
| `title` | text |
| `type` | `plan` |
| `lane` | `quick`, `full` |
| `status` | `active`, `completed`, `abandoned` |
| `features` | feature IDs, may be empty |
| `created`, `updated` | dates |

Required sections:

| Section | Quick lane | Full lane |
|---|---|---|
| `## Purpose` | required | required |
| `## Progress` (timestamped checklist) | required | required |
| `## Validation and Acceptance` | required | required |
| `## Decision Log` | required | required |
| `## Surprises & Discoveries` | optional | required |
| `## Outcomes & Retrospective` | required at completion | required at completion |
| `## Context and Orientation`, `## Plan of Work`, `## Concrete Steps`, `## Idempotence and Recovery`, `## Interfaces and Dependencies` | optional | required |

Lifecycle:

1. `plan new` creates the file in the active folder from the lane's template and, if features are named, sets their `plan` field.
2. The agent updates `Progress` at every stopping point; a partly done step is split into a done item and a remaining item.
3. `plan complete <id>` requires the `Outcomes & Retrospective` section to be non-empty, sets `status: completed` and `updated`, and moves the file unchanged to the completed folder. Plans are moved, never merged into other documents. `plan abandon <id>` does the same with `status: abandoned`.
4. A quick-lane plan SHOULD stay under 80 lines. A change that touches one file and needs one step MAY have no plan at all.
5. Size: no rotation. Completed plans are history. When the completed folder exceeds 200 files a human MAY move a year's plans into `completed/YYYY/`.

Example front matter:

<!-- example-yaml: plan-frontmatter.schema.json -->
```yaml
---
id: 2026-12-09-password-reset
title: Password reset by email
type: plan
lane: full
status: active
features: [F-7k2q]
created: 2026-12-09
updated: 2026-12-11
---
```

### 12.4 Events log: `.harness/local/events/YYYY-MM-DD.jsonl`

Purpose: a machine-written audit trail of what the harness did and saw. No vendor publishes an event-log standard; the record shape is (D), modelled on (S) "Every committed issue mutation writes one ordered record", with `seq`, `ts`, `op`, an ID and an actor, [beads events journal](https://raw.githubusercontent.com/steveyegge/beads/HEAD/docs/reference/events-journal.md).

Rules:

1. One file per UTC day; one JSON object per line; append only.
2. Written only by the CLI, hooks and installer. Agents and humans MUST NOT write it, and the model is never asked to read it; `status` gives a digest instead.
3. It records command IDs, exit codes, durations and counts. It MUST NOT contain prompt text, model output, raw command output, file contents, environment values or absolute paths. `reason` is at most 300 characters. (D, following (S) both vendors redacting prompt text from telemetry by default, [Claude Code monitoring](https://code.claude.com/docs/en/monitoring-usage), [Codex advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).)
4. The folder is ignored by Git. (D. Reason: an append-only file committed on every branch conflicts at end of file on every merge.) The committed history is `history.md`, completed plans, decision records and the evidence stamps.
5. Rotation: files older than `policy.events_retain_days` (default 30) are deleted by `status`. A line that fails to parse is skipped by readers, never repaired.

| Field | Allowed values | Meaning |
|---|---|---|
| `schema_version` | `1` | |
| `ts` | UTC timestamp | |
| `seq` | integer from 1 | Line number within the file. |
| `event` | see below | |
| `session_id` | string or null | From the hook payload, or the `HARNESS_SESSION_ID` environment variable, else null. |
| `tool` | `codex`, `claude`, `antigravity`, `gemini-legacy`, `human`, `ci`, `unknown` | The same tool names as `adapters` in the manifest. From `--tool`, or the `HARNESS_TOOL` environment variable, else `unknown`. |
| `actor` | `cli`, `hook`, `installer` | Which program wrote the record. |
| `data` | object | Only the keys in the schema. |

Event vocabulary (closed; adding a name is a minor version):

| Event | Written by | Required `data` keys |
|---|---|---|
| `session.start` | `hook session-start`, or `status` when no hook is installed | `source` |
| `session.end` | `session end` | none |
| `compaction` | `hook session-start` with source `compact` | `source` |
| `verify.run` | `verify` | `tier`, `run_id`, `result`, `exit_code`, `duration_ms`, `checks`, `failed`, `head`, `tree_dirty` |
| `gate.blocked` | `hook stop` | `run_id`, `consecutive_blocks`, `reason` |
| `gate.released` | `hook stop` | `reason` |
| `feature.added` | `feature add` | `feature_id` |
| `feature.status` | `feature set` | `feature_id`, `from`, `to` |
| `plan.state` | `plan new`, `plan complete`, `plan abandon` | `plan_id`, `to` |
| `decision.recorded` | `docs index` when it first sees a decision record | `path` |
| `change.accepted` | `accept` | `finding_id`, `reason` |
| `baseline.captured` | `baseline capture` | `head` |
| `install.applied` | installer | `action`, `harness_version` |
| `hook.error` | any hook | `hook`, `reason` |

<!-- example: event.schema.json -->
```json
{"schema_version": 1, "ts": "2026-12-11T10:15:18Z", "seq": 12, "event": "verify.run", "session_id": "0195a3f2", "tool": "codex", "actor": "cli", "data": {"tier": "fast", "run_id": "V-20261211T101500Z-k3p9", "result": "fail", "exit_code": 1, "duration_ms": 18250, "checks": 7, "failed": 1, "head": "4f2a9c1", "tree_dirty": true}}
```

<!-- example: event.schema.json -->
```json
{"schema_version": 1, "ts": "2026-12-11T16:13:05Z", "seq": 31, "event": "feature.status", "session_id": null, "tool": "unknown", "actor": "cli", "data": {"feature_id": "F-7k2q", "from": "implemented", "to": "verified", "run_id": "V-20261211T161200Z-a81c"}}
```

### 12.5 Progress, current: `.harness/state/progress/current.md`

Purpose: the one file read at every session start. It answers "where are we and what is next" and nothing else. Sourced basis: (S) "Keep STATE.md under 100 lines. It's a DIGEST, not an archive.", [GSD state template](https://raw.githubusercontent.com/gsd-build/get-shit-done/HEAD/get-shit-done/templates/state.md). No source prescribes a file name; the name is (D).

Front matter (`schemas/progress-current.schema.json`):

| Field | Allowed values | Written by |
|---|---|---|
| `schema_version` | `1` | CLI |
| `updated` | UTC timestamp | agent or CLI, on every change |
| `active_plan` | plan ID or null | agent |
| `active_feature` | feature ID or null | agent |
| `next_action` | at most 300 characters | agent. Must be actionable without reading any other file. |
| `blocked` | boolean | agent |

Body sections, in this order, all required, each a short list:

1. `## Position`: what is in progress, in at most five lines.
2. `## Next`: the next one to three actions.
3. `## Blockers`: open blockers, or "None".
4. `## Recent decisions`: at most five, each one line with a link to its record or plan.

Rules: the file holds no verify result, so running `verify` or a hook never changes it. At most `policy.current_max_lines` lines in total (default 100), enforced by `budget.progress`. It is overwritten, not appended: when something leaves this file it goes to `history.md` or a plan. At most one active plan and one active feature. Two agents working on the same checkout at once is not supported in version 1; use separate Git worktrees. (S) Running live tasks on the same files without worktrees is listed as a common mistake, [Codex best practices](https://learn.chatgpt.com/guides/best-practices).

<!-- example-yaml: progress-current.schema.json -->
```yaml
---
schema_version: 1
updated: 2026-12-11T16:20:00Z
active_plan: 2026-12-09-password-reset
active_feature: F-7k2q
next_action: Commit the verified password-reset change, then run plan complete 2026-12-09-password-reset.
blocked: false
---
```

### 12.6 Progress, history: `.harness/state/progress/history.md`

Purpose: an append-only, human-readable record of sessions. (S) The model follows the free-text progress file written at the end of each session in [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents).

Entry format, appended at the end of the file by `session end` or by the agent following `hx-session-end`:

```markdown
## 2026-12-11T16:25:00Z codex
- Done: password reset flow implemented and verified (F-7k2q).
- Verify: V-20261211T161200Z-a81c full pass.
- Commits: c0ffee1..d00d5ee
- Issues: reset email template still uses the old logo (not in scope).
- Next: complete the plan; start F-m4x9.
```

Rules: entries are never edited or removed; each has the five labelled lines above, any of which may be "none"; at most 12 lines per entry. Rotation: when the file exceeds `policy.history_rotate_lines` (default 500), `session end` moves all entries except the newest ten into `.harness/state/progress/archive/history-YYYY-MM.md`, grouped by the month of each entry. The file is not read at session start; `hx-session-start` reads only its last three entries.

### 12.7 Hand-off note: `.harness/local/handoff.md`

Transient, optional, ignored by Git. Written by `hx-session-end` when work stops mid-task; printed and then deleted by the next `status`. (S) The model is the consumed-once resume file that "gets DELETED after resume", [GSD continue-here template](https://raw.githubusercontent.com/gsd-build/get-shit-done/HEAD/get-shit-done/templates/continue-here.md). It holds what does not belong in durable state: half-formed observations, the exact command to resume. Everything needed to continue on another machine MUST also be in `current.md` and the plan.

### 12.8 Structured docs index: `.harness/state/docs-index.json`

Purpose: a machine-readable map of the project's documents, generated from front matter, so an agent can find the right document without reading the tree and so freshness can be checked. No fetched source specifies an index format or front-matter fields for freshness; this is (D), built on (S) Conductor's index-first reading, [conductor-new-track skill](https://raw.githubusercontent.com/gemini-cli-extensions/conductor/HEAD/skills/conductor-new-track/SKILL.md), (S) MADR front matter, [MADR](https://adr.github.io/madr/), and (S) OpenAI linting its knowledge base for currency, cross-links and structure, [Harness engineering](https://openai.com/index/harness-engineering/).

Scope: every `.md` file under `paths.docs`, plus `ARCHITECTURE.md` in the project root if it exists.

Document front matter (`schemas/doc-frontmatter.schema.json`):

| Field | Required | Allowed values |
|---|---|---|
| `title` | yes | text |
| `type` | yes | `architecture`, `conventions`, `decision`, `explanation`, `how-to`, `reference`, `spec`, `tutorial` |
| `status` | yes | `draft`, `current`, `superseded`; for decisions `proposed`, `accepted`, `rejected`, `deprecated`, `superseded` |
| `owner` | no | text (a role or a team name) |
| `last_reviewed` | no | date |
| `applies_to` | no | globs of the code paths the document describes |
| `date`, `decision-makers` | decisions only | date; list of text |
| `superseded_by` | no | path |

The four types `tutorial`, `how-to`, `reference` and `explanation` are the (S) [Diátaxis](https://diataxis.fr/) forms.

Index entry fields: `path`, `managed`, `title`, `type`, `status`, `owner`, `last_reviewed`, `applies_to`. A document without front matter is indexed with `managed: false`, the title taken from its first heading, and `type` and `status` `unknown`; plans take `type: plan` and their plan status. Unmanaged documents are counted, not failed: an existing docs tree MUST NOT turn the project red. The count is in the baseline and `docs.index` warns if it rises.

Rules: generated only by `docs index`; sorted by `path`; contains no timestamp, so the same tree always gives the same bytes; `docs index --check` exits 1 if the file on disk differs. Links between documents are checked; references to code are written as names, not links. (S) Name important files and types without linking them, because links go stale, [ARCHITECTURE.md essay](https://matklad.github.io/2021/02/06/ARCHITECTURE.md.html). A Markdown mirror of the index was cut: one generated file is enough.

<!-- example: docs-index.schema.json -->
```json
{
  "schema_version": 1,
  "documents": [
    { "path": "ARCHITECTURE.md", "managed": true, "title": "Architecture", "type": "architecture", "status": "current", "owner": "maintainer", "last_reviewed": "2026-11-02", "applies_to": ["src/**"] },
    { "path": "docs/conventions.md", "managed": true, "title": "Project conventions", "type": "conventions", "status": "current", "owner": null, "last_reviewed": "2026-12-11", "applies_to": [] },
    { "path": "docs/decisions/0003-switch-test-runner.md", "managed": true, "title": "Switch the test runner to vitest", "type": "decision", "status": "accepted", "owner": null, "last_reviewed": null, "applies_to": [] },
    { "path": "docs/exec-plans/active/2026-12-09-password-reset.md", "managed": true, "title": "Password reset by email", "type": "plan", "status": "active", "owner": null, "last_reviewed": null, "applies_to": [] },
    { "path": "docs/old-notes.md", "managed": false, "title": "Notes", "type": "unknown", "status": "unknown", "owner": null, "last_reviewed": null, "applies_to": [] }
  ]
}
```

<!-- example-yaml: doc-frontmatter.schema.json -->
```yaml
---
title: Project conventions
type: conventions
status: current
last_reviewed: 2026-12-11
applies_to: []
---
```

### 12.9 Decision records: `docs/decisions/NNNN-title-with-dashes.md`

Purpose: durable decisions with their reasons. Format: (S) MADR 4.0.0, which defines the path `docs/decisions/NNNN-title-with-dashes.md` and optional front matter `status`, `date` and `decision-makers`, [MADR](https://adr.github.io/madr/). The harness adds `title` and `type: decision` so the record is indexed (D).

Required sections: `# <title>`, `## Context and Problem Statement`, `## Considered Options`, `## Decision Outcome`. Numbering: four digits, next free number; a collision between branches is resolved by renumbering the later record. Lifecycle: `proposed`, then `accepted` or `rejected`; later `deprecated` or `superseded` with `superseded_by`. A record is never deleted and its decision text is not rewritten after acceptance; a new record supersedes it. Small decisions inside one piece of work go in the plan's `Decision Log` instead. Size: no rotation.

<!-- example-yaml: doc-frontmatter.schema.json -->
```yaml
---
title: Switch the test runner to vitest
type: decision
status: accepted
date: 2026-12-11
decision-makers: [maintainer]
---
```

### 12.10 Restricted front matter

Because the CLI has no YAML library, front matter MUST use this subset: a block between two `---` lines at the top of the file; one `key: value` per line; values are a plain or double-quoted string, an integer, `true`, `false`, `null`, a flow list `[a, b]`, or a one-level flow map `{k: v, k: v}`. No nesting beyond that, no multi-line values, no anchors, no comments. A value containing `: ` or starting with `[`, `{` or `"` MUST be double-quoted. `state.schema` fails on anything outside the subset. (D.)

## 13. Install manifest and workspace registry

### 13.1 Manifest fields: `.harness/manifest.json`

Sourced basis: (S) Spec Kit's manifest stores `integration`, `version`, `installed_at` and a map of relative path to SHA-256, and refuses absolute paths, `..` segments and symlinked paths, [manifest.py](https://github.com/github/spec-kit/blob/main/src/specify_cli/integrations/manifest.py); (S) GSD Core writes a file manifest "for clean uninstall", [GSD Core architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md). Ownership classes, block records and inserted-key records are (D).

| Field | Meaning |
|---|---|
| `schema_version` | `1` |
| `harness_version` | Installed version. |
| `package.source`, `package.ref`, `package.manifest_sha256` | Where the package came from (a repository URL or `local`), its tag or commit if known, and the SHA-256 of the package's `MANIFEST.sha256`. |
| `installed_at`, `updated_at` | UTC timestamps. |
| `scenario` | `existing-project`, `empty-folder`, `multi-project-child`. |
| `adapters` | Tools the project targets: `codex`, `claude`, `antigravity`, `gemini-legacy`. |
| `components` | Installed component IDs. |
| `git.is_repo`, `git.head_before`, `git.install_commit` | Whether the target was a Git repository, `HEAD` before install, and the install commit. `install_commit` is null at install, because the commit does not exist yet; the next `upgrade` fills it in if it can identify the commit that added the manifest. |
| `files[]` | `path`, `class` (`owned` or `seeded`), `sha256` at install or last upgrade, `component`. |
| `blocks[]` | `file`, `id`, `marker_style` (`html` or `hash`), `body_sha256`, `file_created`, `component`. |
| `merged_keys[]` | `file`, `pointer` (JSON Pointer), `value` (the exact inserted JSON), `value_sha256`, `file_created`, `component`. |
| `backups[]` | `id`, `path`, `created_at`, `reason`. |

### 13.2 Hash rules

1. Hashes are SHA-256 over the file's bytes after converting CRLF to LF, so a checkout with different line endings does not look modified. (D; T9.)
2. `body_sha256` covers the text between the markers, exclusive, normalised the same way.
3. `value_sha256` covers the canonical JSON of the value: keys sorted, no insignificant whitespace.
4. The manifest lists every `owned` and `seeded` file except itself and anything under `.harness/local/`.
5. The installer MUST refuse to record a path that is absolute, contains `..`, or resolves through a symlink.
6. The manifest is the only authority for upgrade and uninstall. Markers and file names are never trusted on their own.
7. After an uninstall without `--purge` the manifest remains and lists only the seeded files that were kept, so a later install or purge still knows them.

### 13.3 Example

<!-- example: manifest.schema.json -->
```json
{
  "schema_version": 1,
  "harness_version": "0.1.0",
  "package": { "source": "local", "ref": "v0.1.0", "manifest_sha256": "3a7bd3e2360a3d29eea436fcfb7e44c735d117c42d1c1835420b6b9942dd4f1b" },
  "installed_at": "2026-12-11T09:31:10Z",
  "updated_at": "2026-12-11T09:31:10Z",
  "scenario": "existing-project",
  "adapters": ["codex", "claude", "antigravity"],
  "components": ["core", "adapter-claude", "hooks-codex"],
  "git": { "is_repo": true, "head_before": "4f2a9c1", "install_commit": null },
  "files": [
    { "path": ".harness/bin/harness.mjs", "class": "owned", "sha256": "0f343b0931126a20f133d67c2b018a3b5b9e2f0d1c7e4a6b8d9f0a1b2c3d4e5f", "component": "core" },
    { "path": ".agents/skills/hx-verify/SKILL.md", "class": "owned", "sha256": "1b4f0e9851971998e732078544c96b36c3d01cedf7caa332359d6f1d83567014", "component": "core" },
    { "path": ".claude/skills/hx-verify/SKILL.md", "class": "owned", "sha256": "1b4f0e9851971998e732078544c96b36c3d01cedf7caa332359d6f1d83567014", "component": "adapter-claude" },
    { "path": "CLAUDE.md", "class": "owned", "sha256": "60303ae22b998861bce3b28f33eec1be758a213c86c93c076dbe9f558c11c752", "component": "adapter-claude" },
    { "path": ".harness/profile.json", "class": "seeded", "sha256": "fd61a03af4f77d870fc21e05e7e80678095c92d808cfb3b5c279ee04c74aca13", "component": "core" }
  ],
  "blocks": [
    { "file": "AGENTS.md", "id": "core", "marker_style": "html", "body_sha256": "a4e624d686e03ed2767c0abd85c14426b0b1157d2ce81d27bb4fe4f6f01d688a", "file_created": false, "component": "core" },
    { "file": ".gitignore", "id": "gitignore", "marker_style": "hash", "body_sha256": "78f5d0e1f9d1f7a3c0d0b4d5a2b9e9e4c3f1a0b2c4d6e8f0a1b3c5d7e9f1a3b5", "file_created": false, "component": "core" }
  ],
  "merged_keys": [
    {
      "file": ".codex/hooks.json",
      "pointer": "/hooks/Stop",
      "value": { "hooks": [{ "type": "command", "command": "node \"$(git rev-parse --show-toplevel)/.harness/bin/harness.mjs\" hook stop --tool codex", "commandWindows": "node \"$(git rev-parse --show-toplevel)/.harness/bin/harness.mjs\" hook stop --tool codex", "timeout": 150, "statusMessage": "Harness: fast verify" }] },
      "value_sha256": "5e884898da28047151d0e56f8dc6292773603d0d6aabbdd62a11ef721d1542d8",
      "file_created": true,
      "component": "hooks-codex"
    }
  ],
  "backups": []
}
```

### 13.4 Workspace registry: `.harness-workspace.json`

Purpose: for a parent folder that holds several projects, a list of which children have a harness. It is a convenience for the human and for `workspace scan`; no agent loads it and nothing reads it as truth. No primary source describes such a file; this is (D).

Rules:

1. It is optional and written only by `workspace scan --write`.
2. It is a cache. Each child's `manifest.json` is authoritative, and the file is rebuilt from the children every time, never edited in place.
3. Its name and location MUST NOT be anything a tool auto-loads: it is not `AGENTS.md`, and it is not under `.codex/`, `.agents/`, `.claude/` or `.gemini/`.
4. Paths are relative to the parent folder, forward slashes.
5. No child project refers to it or to any other path outside its own root.

| Field | Meaning |
|---|---|
| `schema_version` | `1` |
| `generated_at` | UTC timestamp of the scan. |
| `projects[].path` | Child folder, relative to the parent. |
| `projects[].harness_version`, `installed_at`, `adapters` | Copied from the child's manifest. |
| `projects[].manifest_sha256` | SHA-256 of the child's manifest at scan time. |
| `projects[].last_doctor` | null, or `{status, at}` with status `pass`, `warn` or `fail`, from a `doctor` run during the scan. |

<!-- example: workspace.schema.json -->
```json
{
  "schema_version": 1,
  "generated_at": "2026-12-11T17:00:00Z",
  "projects": [
    { "path": "billing-api", "harness_version": "0.1.0", "installed_at": "2026-12-11T09:31:10Z", "adapters": ["codex", "claude", "antigravity"], "manifest_sha256": "2c26b46b68ffc68ff99b453c1d30413413422d706483bfa0f98a5e886266e7ae", "last_doctor": { "status": "pass", "at": "2026-12-11T17:00:00Z" } },
    { "path": "tools/label-printer", "harness_version": "0.1.0", "installed_at": "2026-12-11T11:02:44Z", "adapters": ["codex"], "manifest_sha256": "fcde2b2edba56bf408601fb721fe9b5c338d10ee429ea04fae5511b68fbf8fb9", "last_doctor": null }
  ]
}
```

## 14. Versioning and compatibility

1. The package uses (S) [Semantic Versioning](https://semver.org/), which requires a declared public API. The harness public API is (D): the installed layout of section 3; the schemas; the verify contract of section 11; the hook contract and literal hook entries of section 8; the CLI command surface of section 10; the marker format of section 4; the `core` block text.
2. MAJOR: a change that needs a migration of a state file or the manifest, removes or renames a path, command, exit code, event name or status value, or changes hook blocking behaviour. MINOR: a new optional field, command, check, event name, skill or component. PATCH: fixes that change none of the above. While the version is 0.y.z, anything may change in a minor release, as SemVer allows; the changelog still says so.
3. The package ships `CHANGELOG.md` in (S) [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) form. Every release that changes a hook entry, the `core` block, or a schema MUST say so under the headings "Hooks", "Instruction block" and "Schemas", because the first forces a new hook review in Codex and the second changes agent behaviour.
4. Each state file has its own integer `schema_version`. Schemas evolve additively: a new optional field does not change `schema_version`. A breaking change increments it and ships a migration in the CLI that `upgrade` runs. The CLI MUST refuse to write a state file whose `schema_version` is higher than it knows. Because the schemas set `additionalProperties: false`, an older CLI rejects a file that carries a newer optional field; this is acceptable only because the CLI, the schemas and the state travel together in one project and are upgraded in one commit. A branch that predates an upgrade must merge the upgrade before it can validate newer state.
5. The installed version is recorded in `.harness/VERSION`, `manifest.json` and `registry.json`; `doctor` fails if they disagree.
6. Upgrade is a three-way comparison per `owned` file between the manifest hash (what was installed), the file on disk (what is there) and the new package file:

   | Disk equals manifest | New equals manifest | Action |
   |---|---|---|
   | yes | yes | nothing |
   | yes | no | replace; update the manifest hash |
   | no | yes | keep; report "locally modified" |
   | no | no | stop: conflict. Nothing is applied. The human compares with `upgrade --show <path>` and re-runs with `--keep <path>` (keep the local file; it stays reported as locally modified) or `--take <path>` (replace it; the local version is first copied to a backup). |

   Blocks and merged keys are compared the same way using `body_sha256` and `value_sha256`. `seeded` files are never replaced.
7. Compatibility with tools is recorded in the package `README.md` as a tested-versions table. Sourced starting points: (S) Codex CLI 0.177.1 was the latest on 2026-12-11, [Codex changelog](https://learn.chatgpt.com/docs/changelog); (S) native `AGENTS.md` reading in Claude Code needs v2.1.277 or later, [Claude Code memory](https://code.claude.com/docs/en/memory). The table is empty until the test matrix has run.
8. The harness MUST NOT depend on any feature its vendor marks experimental. (S) Codex rules are "experimental and may change", [Codex rules](https://learn.chatgpt.com/docs/agent-configuration/rules).

## 15. Acceptance criteria

Each is a statement a test can decide. "Fixture" means a prepared test project. All run on Windows (PowerShell and Git Bash) and on one POSIX system.

**Install safety**

- AC-01 `install --dry-run` on any fixture changes no file: a hash of the whole tree before and after is equal.
- AC-02 After `install --apply` on a clean Git fixture, the set of paths reported by `git status --porcelain` equals the set of paths in the plan.
- AC-03 After install on an existing-project fixture, no dependency manifest or lockfile in the fixture has changed.
- AC-04 On an existing-project fixture, the exit code and failure count of each confirmed project command are the same before and after install.
- AC-05 Running `install --dry-run` a second time after a successful install yields a plan with zero actions.
- AC-06 Installing into a fixture with an existing `AGENTS.md` changes only bytes inside the `core` block: the file with the block removed is byte-identical to the original.
- AC-07 Installing into a fixture whose `.claude/settings.json` does not parse stops with exit code 1 and changes no file.
- AC-08 Installing into a fixture with a dirty Git tree stops with exit code 1 and changes no file.
- AC-09 Installing into a fixture with a begin marker but no end marker stops with exit code 1 and changes no file.
- AC-10 Installing into a fixture with a root `AGENTS.override.md`, a symlinked `CLAUDE.md`, or a `.harness/` without a manifest stops and names the finding.
- AC-11 The installed tree contains no symlink or junction and no file outside the paths of section 3.2.
- AC-12 With all components enabled, the installed tree has at most 60 files outside `.harness/local/`, and the `core` block is at most 12 lines.
- AC-13 No file under the user's home directory is created or modified by any command.
- AC-14 `install --apply` with a `plan_hash` that does not match the current plan stops and changes no file.

**Upgrade, uninstall, rollback**

- AC-15 `uninstall --apply` after an unmodified install returns an existing-project fixture to a tree byte-identical to the pre-install tree, except `seeded` files, which remain.
- AC-16 `uninstall --apply --purge` after an unmodified install returns the fixture to a tree byte-identical to the pre-install tree.
- AC-17 Uninstall keeps and reports any `owned` file whose hash no longer matches the manifest.
- AC-18 Uninstall removes exactly the recorded values from `.codex/hooks.json` and `.claude/settings.json`; every other key and value is unchanged.
- AC-19 Upgrade replaces an unmodified `owned` file, keeps a locally modified one whose new version is unchanged, and stops on a file modified on both sides.
- AC-20 Upgrade never changes a `seeded` file except through a migration that increments its `schema_version`.
- AC-21 In a non-Git fixture, `rollback --backup <backup_id>` restores every file the installer changed to its earlier bytes.

**Scenarios**

- AC-22 In an empty-folder fixture the installer does not run `git init` unless given `--git-init`, and with it the first action in the plan is `git init`.
- AC-23 In an empty-folder fixture the seeded profile has every `cmd` null, and `doctor` exits 0 with a `profile incomplete` warning.
- AC-24 In a multi-project fixture with three children, a failure injected in the second child leaves the first and third installed and passing `doctor`.
- AC-25 In a multi-project fixture no file is written in the parent other than `.harness-workspace.json`, and only when `--write` is given.
- AC-26 In a multi-project fixture no installed file in any child contains a path outside that child.
- AC-27 When the parent of the target is itself a Git repository that contains the target as a plain folder, preflight stops and asks.
- AC-28 Preflight lists every `CLAUDE.md`, `.claude/CLAUDE.md`, `CLAUDE.local.md`, `AGENTS.md` and `GEMINI.md` in every ancestor of the target.

**Verify and state**

- AC-29 `verify` exits 0, 1 or 3 and never 2; its last stdout line matches `^VERIFY (fast|full) (pass|fail|error) `.
- AC-30 Every `ERROR` and `WARN` line contains ` | fix: `.
- AC-31 A command that failed at baseline and fails again yields `baseline-red` and exit code 0; the same command failing after it has once passed yields exit code 1.
- AC-32 Editing the `title` of an existing feature by hand makes `verify` exit 1 with a `state.features` finding; `accept` for that finding makes it exit 0.
- AC-33 `feature set <id> verified` leaves the status unchanged when `verify --full` exits non-zero.
- AC-34 Every example in this file validates against its schema, and every schema is valid JSON Schema 2020-12.
- AC-35 Every state file written by the CLI validates against its schema after every command.
- AC-36 `docs index` run twice on an unchanged tree produces byte-identical output.
- AC-37 A 101-line `current.md` makes `verify` exit 1; a pre-existing 236-line `AGENTS.md` recorded in the baseline does not.
- AC-38 No events file contains an absolute path, and no record contains a key outside the schema.

**Hooks**

- AC-39 Every `hook` call exits 0 or 2, including when `.harness/profile.json` is missing, stdin is empty, or stdin is not JSON.
- AC-40 `hook stop` exits 2 at most `max_consecutive_blocks` times in a row for one `session_id`, then exits 0.
- AC-41 `hook stop` and `hook pre-tool-use` print nothing on stdout.
- AC-42 `hook pre-tool-use --tool claude` exits 2 for an edit to `.harness/manifest.json` and 0 for an edit to a source file.
- AC-43 With hooks installed and all fixtures trusted by a human, a session in each supported tool shows the digest at start and is sent back to work once by a failing fast verify. (Needs the executed matrix; `OPEN-QUESTIONS.md` T2.)

**Skills and adapters**

- AC-44 Each `SKILL.md` has exactly the front-matter keys `name` and `description`, `name` equals the folder name, and the description is double-quoted and at most 1024 characters.
- AC-45 The files under `.claude/skills/hx-*` are byte-identical to those under `.agents/skills/hx-*`; `doctor` fails if they differ.
- AC-46 A new `CLAUDE.md` created by the installer is exactly `@AGENTS.md` followed by a newline.

## 16. Schemas

One schema per machine-readable file, in `schemas/` of this document set and copied to `.harness/schemas/` on install:

| Schema file | Validates |
|---|---|
| `manifest.schema.json` | `.harness/manifest.json` |
| `registry.schema.json` | `.harness/state/registry.json` |
| `features.schema.json` | `.harness/state/features.json` |
| `baseline.schema.json` | `.harness/state/baseline.json` |
| `docs-index.schema.json` | `.harness/state/docs-index.json` |
| `profile.schema.json` | `.harness/profile.json` |
| `event.schema.json` | one line of `.harness/local/events/YYYY-MM-DD.jsonl` |
| `verify-summary.schema.json` | `.harness/local/verify/<run_id>/summary.json` and `verify --json` output |
| `workspace.schema.json` | `.harness-workspace.json` |
| `doc-frontmatter.schema.json` | front matter of managed documents and decision records |
| `plan-frontmatter.schema.json` | front matter of plans |
| `progress-current.schema.json` | front matter of `.harness/state/progress/current.md` |

Rules:

1. Schemas use (S) JSON Schema draft 2020-12, [JSON Schema specification](https://json-schema.org/specification).
2. Because the CLI validates without a library, schemas MUST use only these keywords: `$schema`, `$id`, `$defs`, `$ref` (to `#/$defs/...` only), `title`, `description`, `type`, `enum`, `const`, `properties`, `required`, `additionalProperties`, `items`, `oneOf`, `pattern`, `minLength`, `maxLength`, `minimum`, `maximum`, `minItems`. The build MUST test the built-in validator against a full 2020-12 validator on the same inputs. (D.)
3. Rules that the keyword subset cannot express (required `data` keys per event, sort order, that a plan ID equals its file name) are checked by `state.schema` in code; allowed status transitions are enforced by `feature set`. All are listed in this document.
4. `.harness/local/gate.json` is internal to the CLI and has no published schema.
