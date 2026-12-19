# Gemini CLI configuration surface and cross-tool open standards (AGENTS.md, Agent Skills, MCP) — state as of 2026-12-11

Reading notes for the report writer:

- All pages were fetched live on 2026-12-11. Most fetches came back as a summariser's paraphrase, not raw page text, so prose below is paraphrase unless it is in a code span. File names, config keys and event names are reproduced as the fetch returned them. Only the agentskills.io pages (specification, client-implementation guide) and the Claude Code memory page were read as raw text.
- `UNVERIFIED` marks anything not confirmed on a fetched page.
- Two redirects changed where vendor docs live: `developers.openai.com/codex/...` 308-redirects to `learn.chatgpt.com/docs/...`, and `cursor.com/docs/...` 308-redirects to `docs.grok.com/build/...`. Citations use the URL actually fetched.

## 1. Gemini CLI: project configuration surface (and its replacement, Antigravity CLI)

### Takeaway
Gemini CLI is no longer Google's primary terminal agent: free, Google AI Pro and Ultra users were moved to Antigravity CLI (`agy`) on 2026-06-18, and Gemini CLI is now maintained for enterprise Gemini Code Assist and paid API-key use. A "Gemini adapter" therefore has two targets with different layouts: legacy Gemini CLI (`.gemini/`, `GEMINI.md`, `context.fileName`) and Antigravity (`.agents/`, native `AGENTS.md` and `GEMINI.md`), and the Antigravity layout is the closer match to Codex.

### Cited Findings

**Status of Gemini CLI (most important finding)**
- Google announced the transition on 2026-05-19. Gemini CLI and the Gemini Code Assist IDE extensions stopped serving Google AI Pro and Ultra subscribers, and free Gemini Code Assist for individuals users, on 2026-06-18. — [Google Developers Blog](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/)
- Organisations on Gemini Code Assist Standard or Enterprise licences, or using Code Assist for GitHub through Google Cloud, keep access unchanged; Gemini CLI also stays available through paid Gemini and Gemini Enterprise Agent Platform API keys. — [Google Developers Blog](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/)
- Antigravity CLI keeps Agent Skills, Hooks, Subagents and Extensions (renamed Antigravity plugins); Google says there is no 1:1 feature parity at launch. It is written in Go and shares its harness with the Antigravity 2.0 desktop app. — [Google Developers Blog](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/)
- The gemini-cli README describes the tool as an open-source terminal agent maintained for enterprise Gemini Code Assist workflows on Google Cloud, says it is not optimised for Gemini 4+, and links the migration guide. It does not use the words "deprecated" or "sunset". — [google-gemini/gemini-cli README](https://github.com/google-gemini/gemini-cli)
- Every geminicli.com docs page fetched carries a banner saying Gemini CLI was replaced by Antigravity CLI on 2026-06-18; the skills page shows "Last updated: Apr 30, 2026". — [geminicli.com GEMINI.md page](https://geminicli.com/docs/cli/gemini-md/); [geminicli.com skills page](https://geminicli.com/docs/cli/skills/)

**GEMINI.md context hierarchy (Gemini CLI)**
- Load order: (1) global `~/.gemini/GEMINI.md`; (2) `GEMINI.md` files in the configured workspace directories and their parent directories; (3) just-in-time: when a tool accesses a file or directory, the CLI scans that directory and its ancestors up to a trusted root. All found files are concatenated and sent with every prompt. — [geminicli.com GEMINI.md page](https://geminicli.com/docs/cli/gemini-md/)
- Imports use `@file.md`, with relative or absolute paths, for example `@./components/instructions.md` and `@../shared/style-guide.md`. — [geminicli.com GEMINI.md page](https://geminicli.com/docs/cli/gemini-md/)
- `/memory show` displays the concatenated memory; `/memory reload` re-scans all `GEMINI.md` files. The page lists only these two subcommands. — [geminicli.com GEMINI.md page](https://geminicli.com/docs/cli/gemini-md/)
- `context.fileName` accepts a string or a list. The Gemini docs example is `{"context": {"fileName": ["AGENTS.md", "CONTEXT.md", "GEMINI.md"]}}` (in addition to `GEMINI.md`); the agents.md FAQ example is `{ "context": { "fileName": "AGENTS.md" } }` in `.gemini/settings.json` (instead of `GEMINI.md`). — [geminicli.com GEMINI.md page](https://geminicli.com/docs/cli/gemini-md/); [agents.md](https://agents.md/)
- Project-root boundary: `context.memoryBoundaryMarkers` defaults to `[".git"]`. Related keys: `context.discoveryMaxDirs` (default `200`), `context.includeDirectories` (default `[]`), `context.loadMemoryFromIncludeDirectories` (default `false`), `context.includeDirectoryTree` (default `true`). The `.env` search also treats the directory containing `.git` as the project root. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)

**settings.json locations and precedence (Gemini CLI)**
- System defaults: `/etc/gemini-cli/system-defaults.json` (Linux), `C:\ProgramData\gemini-cli\system-defaults.json` (Windows), `/Library/Application Support/GeminiCli/system-defaults.json` (macOS); override path with `GEMINI_CLI_SYSTEM_DEFAULTS_PATH`. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- User: `~/.gemini/settings.json`. Project: `.gemini/settings.json` in the project root. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- System override: `/etc/gemini-cli/settings.json`, `C:\ProgramData\gemini-cli\settings.json`, `/Library/Application Support/GeminiCli/settings.json`; override path with `GEMINI_CLI_SYSTEM_SETTINGS_PATH`. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- Precedence, lowest to highest: defaults, system defaults file, user settings, project settings, system settings file, environment variables, command-line arguments. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- Settings values can reference `$VAR_NAME`, `${VAR_NAME}` or `${VAR_NAME:-DEFAULT_VALUE}`. `GEMINI_SYSTEM_MD` replaces the built-in system prompt. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)

**Custom commands (Gemini CLI)**
- User commands live in `~/.gemini/commands/`, project commands in `<project-root>/.gemini/commands/`; a project command beats a same-named user command. Subdirectories namespace with colons: `git/commit.toml` becomes `/git:commit`. — [geminicli.com custom commands](https://geminicli.com/docs/cli/custom-commands/)
- TOML fields: `prompt` (required), `description` (optional). `{{args}}` is replaced by the typed arguments; `!{...}` injects shell output after a confirmation; `@{...}` injects file or directory contents and respects `.gitignore` and `.geminiignore`. — [geminicli.com custom commands](https://geminicli.com/docs/cli/custom-commands/)

**Extensions (Gemini CLI)**
- Manifest `gemini-extension.json` fields: `name`, `version`, `description`, `migratedTo`, `mcpServers`, `contextFileName` (defaults to `GEMINI.md` when present), `excludeTools`, `settings`, `themes`, `plan.directory`. — [geminicli.com extensions reference](https://geminicli.com/docs/extensions/reference/)
- Layout: `commands/` (TOML), `skills/<name>/SKILL.md`, `agents/` (preview), `hooks/hooks.json`, `policies/`. Extensions load from `~/.gemini/extensions`. Variables: `${extensionPath}`, `${workspacePath}`, `${/}`. — [geminicli.com extensions reference](https://geminicli.com/docs/extensions/reference/)
- Commands: `gemini extensions install <source>` (copies), `gemini extensions link <path>` (symlinks), `uninstall`, `enable|disable <name> [--scope user|workspace]`, `update`, `new`, `config`. On conflicts workspace configuration wins, and a `settings.json` MCP server beats a same-named extension server. — [geminicli.com extensions reference](https://geminicli.com/docs/extensions/reference/)

**Hooks (Gemini CLI)**
- Eleven events: `BeforeTool`, `AfterTool`, `BeforeAgent`, `AfterAgent`, `BeforeModel`, `BeforeToolSelection`, `AfterModel`, `SessionStart`, `SessionEnd`, `Notification`, `PreCompress`. The same eleven names appear as `hooks.*` settings keys. — [geminicli.com hooks reference](https://geminicli.com/docs/hooks/reference/); [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- Config lives in `settings.json` under `hooks`: each event maps to an array of definitions with `matcher` (optional), `sequential` (optional) and `hooks` (required array). Each hook has `type` (only `"command"`), `command`, and optional `name`, `timeout` (milliseconds, default 60000), `description`. — [geminicli.com hooks reference](https://geminicli.com/docs/hooks/reference/)
- `hooksConfig.enabled` defaults to `true`; `hooksConfig.disabled` and `hooksConfig.notifications` also exist. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- Matchers: a regex on the tool name for `BeforeTool`/`AfterTool`, an exact string for lifecycle events. Built-in tool names are for example `read_file`, `run_shell_command`; MCP tools are `mcp_<server_name>_<tool_name>`. — [geminicli.com hooks reference](https://geminicli.com/docs/hooks/reference/)
- stdin JSON common fields: `session_id`, `transcript_path`, `cwd`, `hook_event_name`, `timestamp`. Tool events add `tool_name`, `tool_input` (and `tool_response` on `AfterTool`). — [geminicli.com hooks reference](https://geminicli.com/docs/hooks/reference/)
- stdout JSON common fields: `systemMessage`, `suppressOutput`, `continue`, `stopReason`, `decision` (`allow`, `deny`, alias `block`), `reason`; event-specific data goes in `hookSpecificOutput` (for example `additionalContext`, `tool_input`). Scripts must print nothing to stdout except the final JSON. — [geminicli.com hooks reference](https://geminicli.com/docs/hooks/reference/)
- Exit codes: `0` success (stdout parsed as JSON); `2` blocks, with stderr as the reason (`BeforeTool` blocks the tool, `AfterAgent` rejects the response and retries); other codes are non-fatal warnings. — [geminicli.com hooks reference](https://geminicli.com/docs/hooks/reference/)

**Agent Skills (Gemini CLI)**
- Discovery tiers, lowest to highest precedence: built-in, extension skills, user (`~/.gemini/skills/` or `~/.agents/skills/`), workspace (`.gemini/skills/` or `.agents/skills/`). Within a tier `.agents/skills/` beats `.gemini/skills/`. — [geminicli.com skills page](https://geminicli.com/docs/cli/skills/)
- Name and description go into the system prompt at session start; the model calls the `activate_skill` tool, the user confirms, then the SKILL.md body and folder structure are added and the skill directory becomes an allowed path. — [geminicli.com skills page](https://geminicli.com/docs/cli/skills/)
- Commands: `/skills list|link|disable|enable|reload`; `gemini skills list`, `gemini skills install <git URL or local directory> [--path] [--consent]`, `gemini skills uninstall <name>`, with `--scope user|workspace`. Settings `skills.enabled` (default `true`) and `skills.disabled`. — [geminicli.com skills page](https://geminicli.com/docs/cli/skills/); [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)

**Subagents (Gemini CLI)**
- Definitions: `.gemini/agents/*.md` (project) and `~/.gemini/agents/*.md` (user), Markdown with YAML frontmatter; the body is the system prompt. Fields: `name`, `description` (both required), `kind` (`local` or `remote`), `tools`, `mcpServers`, `model`, `temperature`, `max_turns` (default 30), `timeout_mins` (default 10). — [geminicli.com subagents](https://geminicli.com/docs/core/subagents/)
- Built-ins: `codebase_investigator`, `cli_help`, `generalist` (enabled), `browser_agent` (disabled). Invoke automatically or with `@name`. Remote subagents use the Agent-to-Agent protocol (`kind: remote`). The off switch is `experimental.enableAgents` (default `true`). — [geminicli.com subagents](https://geminicli.com/docs/core/subagents/); [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)

**Checkpointing, sandbox, trusted folders, .geminiignore (Gemini CLI)**
- Checkpointing is off by default; enable with `general.checkpointing.enabled`. Snapshots go to a shadow Git repo at `~/.gemini/history/<project_hash>`, conversation JSON to `~/.gemini/tmp/<project_hash>/checkpoints`; `/restore` lists or restores. — [geminicli.com checkpointing](https://geminicli.com/docs/cli/checkpointing/)
- Sandbox keys: `tools.sandbox` (boolean, profile path, or `"docker"`, `"podman"`, `"lxc"`, `"windows-native"`), `tools.sandboxAllowedPaths`, `tools.sandboxNetworkAccess`, `security.toolSandboxing` (default `false`), env `GEMINI_SANDBOX`, macOS `SEATBELT_PROFILE`. Custom profiles can live in `.gemini/`, for example `.gemini/sandbox.Dockerfile`. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- Trusted folders: an untrusted folder does not load project `.gemini/settings.json`, project `.env`, MCP servers, or custom TOML commands, and turns off tool auto-acceptance. Trust file: `~/.gemini/trustedFolders.json` (`GEMINI_CLI_TRUSTED_FOLDERS_PATH` moves it). In headless mode an untrusted folder throws `FatalUntrustedWorkspaceError` unless `--skip-trust` or `GEMINI_CLI_TRUST_WORKSPACE=true` is set. — [geminicli.com trusted folders](https://geminicli.com/docs/cli/trusted-folders/)
- Conflict: the trusted-folders page says folder trust is off by default; the configuration reference lists `security.folderTrust.enabled` default `true`. — [geminicli.com trusted folders](https://geminicli.com/docs/cli/trusted-folders/); contradicted by [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- `.geminiignore` sits in the project root, uses `.gitignore`-style syntax (`#`, globs, trailing `/`, leading `/`, `!`), and needs a session restart to apply. Settings: `context.fileFiltering.respectGitIgnore` and `respectGeminiIgnore` (both default `true`), `customIgnoreFilePaths`. — [geminicli.com .geminiignore](https://geminicli.com/docs/cli/gemini-ignore/); [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)

**Antigravity (CLI `agy`, App, IDE) discovery layout**
- Workspace scope, checked in the workspace folder and each parent up to the repository root: `AGENTS.md`, `GEMINI.md`, `.agents/AGENTS.md`, `.agents/GEMINI.md`, `.agents/rules/*.md`, `.agents/skills/<name>/SKILL.md`, `.agents/agents/<name>.md` or `.agents/agents/<name>/agent.md`, `.agents/plugins/<plugin-folder>/`, `.agents/hooks.json`, `.agents/mcp_config.json`, and manifests `.agents/skills.json`, `rules.json`, `agents.json`, `plugins.json`. — [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/); [Antigravity rules](https://antigravity.google/docs/rules/)
- Global scope: the same layout under `~/.gemini/config/`, plus `~/.gemini/AGENTS.md` and `~/.gemini/GEMINI.md`. CLI-only skill folders: `~/.gemini/antigravity-cli/skills/` and `~/.gemini/skills/`. — [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/)
- Root detection: discovery walks from the workspace folder (for the CLI, the folder where `agy` starts plus `--add-dir` folders) up to the folder containing `.git`. With no repository, only the workspace folder is checked. — [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/)
- Subfolders below the workspace are not searched: `src/routes/AGENTS.md` is not loaded when the repo root is open, even when the agent edits files there. Starting in `services/api/` loads `services/api/.agents/` plus the repo-root `.agents/`. — [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/); [Antigravity rules](https://antigravity.google/docs/rules/)
- Rules are cumulative (none overrides another). `AGENTS.md`/`GEMINI.md` take no frontmatter and are always on. Files in `rules/` must start with frontmatter declaring `trigger`: `always_on`, `model_decision`, `glob` or `manual`; files without a valid trigger are silently discarded. — [Antigravity rules](https://antigravity.google/docs/rules/)
- Limits: 24,000 bytes per rule file after includes (larger files are truncated); active global and always-on rules share a 20,000-token budget, beyond which the largest files become pointers. Include syntax is `@[label](path)`. — [Antigravity rules](https://antigravity.google/docs/rules/)
- Legacy folders `.agent/`, `_agents/`, `_agent/` are recognised; `.claude` and `.codex` are not mentioned as discovery sources. — [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/)
- Antigravity skills: `description` is required, `name` is optional and defaults to the folder name; each skill becomes a slash command in the CLI. The page calls skills an open standard and links agentskills.io. — [Antigravity skills](https://antigravity.google/docs/skills/)
- Antigravity hooks: file `.agents/hooks.json` (workspace) or `~/.gemini/config/hooks.json` (global); hooks in `~/.gemini/antigravity-cli/settings.json` are not loaded. Events: `SessionStart`, `PreToolUse`, `PostToolUse`, `PreInvocation`, `PostInvocation`, `Stop`. Top-level keys are hook names, each mapping events to handler arrays; only `"command"` handlers; `timeout` in seconds (default 30). — [Antigravity hooks](https://antigravity.google/docs/hooks/)
- Antigravity hook payloads use camelCase (`conversationId`, `workspacePaths`, `transcriptPath`, `hookEventName`, `cwd`, `toolCall`); `PreToolUse` output requires `decision` (`allow`, `auto_approve`, `deny`, `ask`, `force_ask`, `deny_unless_prior_grant`). Tool names for matchers include `read_file`, `write_file`, `edit_file`, `run_command`, `call_mcp_tool`, `invoke_subagent`. — [Antigravity hooks](https://antigravity.google/docs/hooks/)

**Gemini CLI to Antigravity migration**
- Workspace `GEMINI.md` and `AGENTS.md` files and global `~/.gemini/GEMINI.md` need no edits. — [Antigravity gcli migration](https://antigravity.google/docs/cli/gcli-migration)
- Workspace skills must be moved manually from `.gemini/skills/` to `.agents/skills/`; global skills can stay in `~/.gemini/skills/`. — [Antigravity gcli migration](https://antigravity.google/docs/cli/gcli-migration)
- `agy plugin import gemini` converts extensions to plugins; legacy custom commands become skills. — [Antigravity gcli migration](https://antigravity.google/docs/cli/gcli-migration)
- MCP moves from inline `mcpServers` in `~/.gemini/settings.json` to `~/.gemini/config/mcp_config.json` (global) and `.agents/mcp_config.json` (workspace); remote servers use the key `serverUrl` instead of `url`/`httpUrl`. — [Antigravity gcli migration](https://antigravity.google/docs/cli/gcli-migration)

**Jules, Gemini Code Assist, Conductor**
- Jules automatically looks for `AGENTS.md` in the repository root and supports optional environment setup scripts. The Jules docs page showed no Antigravity banner. — [Jules docs](https://jules.google/docs/)
- Gemini Code Assist IDE extensions stopped serving individual and AI Pro/Ultra users on 2026-06-18; enterprise licences continue. — [Google Developers Blog](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/)

### Inferences
- For new work the Google adapter should target Antigravity's `.agents/` layout and root `AGENTS.md`; a legacy Gemini CLI adapter is one small `.gemini/settings.json` (`context.fileName`) plus hooks, and matters only for enterprise Code Assist users.
- Because Gemini CLI already prefers `.agents/skills/` over `.gemini/skills/` and Antigravity reads only `.agents/skills/` at workspace level, a harness should never write skills to `.gemini/skills/`.
- Empty folder without `.git`: Antigravity checks only the start folder; Gemini CLI's boundary marker is `.git`, so behaviour above an unmarked folder is not documented (see Gaps). An installer should either run `git init` or keep every harness file in the folder the agent is launched from.
- Multi-project parent directory: neither Gemini CLI nor Antigravity loads a child project's files when started at the parent, except Gemini CLI's just-in-time `GEMINI.md` loading. Antigravity explicitly does not load subfolder `AGENTS.md`, so per-project instructions only apply when the agent is launched inside that project.
- Gemini CLI hooks (`BeforeTool`, snake_case stdin, milliseconds) and Antigravity hooks (`PreToolUse`, camelCase stdin, seconds, named-hook top level) are two different contracts from the same vendor; one hook config cannot serve both.

### Gaps
- What Gemini CLI does when no `.git` marker exists, or when a `GEMINI.md` sits above the marker, was not stated on the fetched pages. `UNVERIFIED`.
- The full `/memory` command list (for example `/memory add`, `/memory list`) was not on the fetched page beyond `show` and `reload`. `UNVERIFIED`.
- Whether folder trust is on or off by default in current Gemini CLI is contradictory between two official pages (see above).
- Whether hooks, skills and `GEMINI.md` load in an untrusted Gemini CLI folder is not stated on the trusted-folders page.
- Antigravity hook exit-code semantics and trust requirements, Antigravity subagent file format, permissions, sandbox and ignore-file pages were not fetched. `UNVERIFIED`.
- Whether Antigravity CLI honours `context.fileName` or `.gemini/settings.json` at all was not stated; the migration page names no settings file path.
- Current maintenance cadence and latest release of Gemini CLI were not visible on the README fetch.

## 2. Google's guidance on agent harnesses and context engineering (Conductor, Antigravity docs, ADK)

### Takeaway
Google's published guidance is "start with the simplest extension": skills first for repeatable steps, rules for always-on habits, hooks for guardrails that must always fire, plugins only as packaging. Conductor shows Google's context-driven development pattern, with project context kept as versioned Markdown beside the code.

### Cited Findings
- Antigravity's "ways to extend" ordering: built-in tools, then skills (plain text, loaded only when needed), then MCP for live external access, MCP Apps, sidecars, and plugins, which the page calls just the shipping box for skills, MCP connections, custom agents, rules and hooks. — [Antigravity: Extending Antigravity](https://antigravity.google/docs/learn/extending-antigravity/)
- Rules set always-on habits such as tone or naming; hooks run automatic checks before or after an action so guardrails always fire; custom agents are specialist roles with their own instructions and allowed tools. — [Antigravity: Extending Antigravity](https://antigravity.google/docs/learn/extending-antigravity/)
- Antigravity deprecates workflows in favour of skills. — [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/)
- Conductor is now described as a plugin for AI coding agents including Antigravity and Claude Code, enabling spec-driven development with the lifecycle Context, then Spec and Plan, then Implement. — [gemini-cli-extensions/conductor](https://github.com/gemini-cli-extensions/conductor)
- Conductor install: `agy plugins install https://github.com/gemini-cli-extensions/conductor` (Antigravity); `/plugin marketplace add gemini-cli-extensions/conductor` then `/plugin install conductor` (Claude Code). — [gemini-cli-extensions/conductor](https://github.com/gemini-cli-extensions/conductor)
- Conductor commands: `/conductor:conductor-setup`, `/conductor:conductor-new-track`, `/conductor:conductor-implement`, `/conductor:conductor-status`, `/conductor:conductor-revert`, `/conductor:conductor-review`. — [gemini-cli-extensions/conductor](https://github.com/gemini-cli-extensions/conductor)
- Conductor files: `conductor/product.md`, `conductor/product-guidelines.md`, `conductor/tech-stack.md`, `conductor/workflow.md`, `conductor/code_styleguides/`, `conductor/tracks.md`, `conductor/tracks/<track_id>/spec.md`, `plan.md`, `metadata.json`. — [gemini-cli-extensions/conductor](https://github.com/gemini-cli-extensions/conductor)

### Inferences
- Conductor's command names differ from older write-ups (`/conductor:setup`, `/conductor:newTrack`); the README now uses the `conductor-` prefixed forms, and the README no longer presents Conductor as a Gemini CLI extension.
- Conductor's split maps cleanly onto a tool-neutral harness core: stable project context files (product, tech stack, workflow), plus per-task `spec.md` and `plan.md` folders. None of it depends on a vendor directory.
- Google's skills-first ordering agrees with the Agent Skills progressive-disclosure model (section 4) and with the research finding that always-loaded context has a cost (section 8).

### Gaps
- ADK docs and Google Cloud blog posts on context engineering were not fetched. `UNVERIFIED`; no claims are made about them.
- `conductor/index.md` was not mentioned on the README.
- The Antigravity "Verification and guardrails" and "Best practices" pages were not fetched.

## 3. AGENTS.md standard

### Takeaway
AGENTS.md is plain Markdown with no required fields, stewarded by the Agentic AI Foundation under the Linux Foundation, and as of December 2026 it is read natively by Codex, Antigravity, Jules, Copilot, the Cursor-lineage docs and, since v2.1.277, Claude Code. It is the one instruction file that needs no adapter for the three target tools, with two limits: Claude Code ignores it when any `CLAUDE.md` is present, and legacy Gemini CLI needs `context.fileName`.

### Cited Findings
- AGENTS.md is described as a simple, open format for guiding coding agents, a README for agents. There are no required fields; it is standard Markdown. — [agents.md](https://agents.md/)
- Suggested sections: project overview, build and test commands, code style guidelines, testing instructions, security considerations; also commit or PR guidelines and deployment steps. — [agents.md](https://agents.md/)
- Conflict rule: the closest AGENTS.md to the edited file wins, and explicit user chat prompts override everything. Monorepos can place one per subproject; the site says the main OpenAI repo had 88. — [agents.md](https://agents.md/)
- Tools listed on agents.md: Codex, Jules, Factory, Aider, goose, opencode, Zed, Warp, VS Code, Devin, UiPath Autopilot and Coded Agents, Junie, Amp, Cursor, RooCode, Gemini CLI, Kilo Code, Phoenix, Semgrep, GitHub Copilot coding agent, Ona, Windsurf, Augment Code. Claude Code is not on the list. — [agents.md](https://agents.md/)
- Site-documented bridges: Aider needs `read: AGENTS.md` in `.aider.conf.yml`; Gemini CLI needs `context.fileName` in `.gemini/settings.json`; renames use `mv AGENT.md AGENTS.md && ln -s AGENTS.md AGENT.md`. — [agents.md](https://agents.md/)
- The site says the format is used by over 60k open-source projects and is stewarded by the Agentic AI Foundation under the Linux Foundation. — [agents.md](https://agents.md/)
- The Linux Foundation announced the Agentic AI Foundation on 2025-12-09 with founding contributions MCP (Anthropic), goose (Block) and AGENTS.md (OpenAI). (Read from search-result summary of the press release, not a full fetch.) — [Linux Foundation press release](https://www.linuxfoundation.org/press/linux-foundation-announces-the-formation-of-the-agentic-ai-foundation)
- Codex: global scope reads `AGENTS.override.md` else `AGENTS.md` in `~/.codex` (or `CODEX_HOME`); project scope walks from the project root down to the cwd, taking at most one file per directory (`AGENTS.override.md`, then `AGENTS.md`, then `project_doc_fallback_filenames`). Files concatenate root-first so nearer files come later. — [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md)
- Codex size cap: `project_doc_max_bytes`, default 32 KiB; Codex stops adding files at the limit. If no project root is found, only the current directory is checked. — [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md)
- Codex root detection: a directory containing `.git` by default; `project_root_markers` customises it, and `project_root_markers = []` treats the cwd as the root. — [Codex advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced)
- Claude Code reads `AGENTS.md` natively from v2.1.277, but by default only when there is no `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` in the working directory or above it. `~/.claude/CLAUDE.md`, managed `CLAUDE.md` and `.claude/rules/` do not count and keep loading alongside. — [Claude Code memory docs](https://code.claude.com/docs/en/memory)
- Claude Code loads every `AGENTS.md` and `.claude/AGENTS.md` in the cwd and above at session start, and a subdirectory's `AGENTS.md` on demand when it reads a file there. `@path` imports inside AGENTS.md are expanded. — [Claude Code memory docs](https://code.claude.com/docs/en/memory)
- Claude Code "Project instructions" setting values include `claude-md-or-agents-md` (default), `claude-md-and-agents-md`, `claude-md`, `managed-only`. Adding a `CLAUDE.local.md` stops AGENTS.md loading under the default. — [Claude Code memory docs](https://code.claude.com/docs/en/memory)
- The setting can be written to a settings file as `"pluginConfigs": {"cc-plugin-agents-md@builtin": {"options": {"instructionFiles": "claude-md-and-agents-md"}}}`. Claude Code reads this entry only from `~/.claude/settings.json`, a `--settings` file or managed settings, and ignores it in project and local settings files. Before v2.1.285 the plugin ID was `agents-md@builtin`. — [Claude Code memory docs](https://code.claude.com/docs/en/memory)
- Claude Code fallbacks: a `CLAUDE.md` containing `@AGENTS.md`, or `ln -s AGENTS.md CLAUDE.md`. Edit and Write refuse to write through the symlink. Before v2.1.281 some sessions (Bedrock, telemetry disabled) read only `CLAUDE.md`. — [Claude Code memory docs](https://code.claude.com/docs/en/memory)
- Claude Code recommends under 200 lines per CLAUDE.md, says longer files reduce adherence, and notes imports do not reduce context cost. Import depth is four hops. — [Claude Code memory docs](https://code.claude.com/docs/en/memory)
- GitHub Copilot: one or more `AGENTS.md` anywhere in the repo, nearest in the directory tree takes precedence; alternatively a single root `CLAUDE.md` or `GEMINI.md`. — [GitHub Docs: repository instructions](https://docs.github.com/en/copilot/how-tos/configure-custom-instructions/add-repository-instructions)
- Antigravity reads `AGENTS.md` and `GEMINI.md` in the workspace folder and parents up to the repo root, cumulatively, but not in subfolders. — [Antigravity rules](https://antigravity.google/docs/rules/)

### Inferences
- "Nearest file wins" is not uniform. Codex and Claude Code concatenate root-to-leaf (nearer file read last); Copilot says nearest takes precedence; Antigravity ignores files below the launch folder. A harness should not rely on a nested AGENTS.md overriding the root file; nested files should only add local detail.
- Safest portable setup: a root `AGENTS.md` as the single source, no `CLAUDE.md` at all (so Claude Code reads AGENTS.md directly), or, where a `CLAUDE.md` is needed for Claude-only content or older versions, a `CLAUDE.md` whose first line is `@AGENTS.md`. A symlink is weaker on Windows and blocks edits through the link.
- A harness cannot switch Claude Code to "read both files" from inside the project, because the `instructionFiles` option is ignored in project and local settings. The in-repo bridge is therefore the `@AGENTS.md` import.
- Multi-project parent directory: under Claude Code's default, a `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` in any ancestor (such as the parent folder) counts, so it suppresses `AGENTS.md` loading in every child project. Each child then needs its own `CLAUDE.md` with `@AGENTS.md`, or the parent must hold no `CLAUDE.md`.
- Keep the root file well under both Codex's 32 KiB combined cap and Antigravity's 24,000-byte per-file cap; Claude's 200-line target is the tightest practical guide.
- The agents.md supporter list is out of date for Claude Code, since Anthropic's own docs now document native support.

### Gaps
- AAIF governance details for AGENTS.md (maintainers, versioning, any formal spec beyond the website) were not found on a fetched page.
- Native AGENTS.md behaviour of Aider, Zed, Windsurf, Amp, Factory and opencode was not checked on each vendor's docs; only the agents.md list was used.
- The default value of `project_doc_fallback_filenames` is not stated on the Codex pages fetched.

## 4. Agent Skills open standard (agentskills.io)

### Takeaway
The specification fixes only what is inside a skill folder: a `SKILL.md` with `name` and `description` frontmatter, plus optional `scripts/`, `references/`, `assets/`. Where skills live is convention, and `.agents/skills/` is the shared project location documented by Codex, Antigravity and Gemini CLI (and, per a third-party installer's table only, Cursor and Copilot), while Claude Code's docs list only `.claude/skills/`.

### Cited Findings
- A skill is a directory containing at minimum `SKILL.md`; optional `scripts/`, `references/`, `assets/`. — [Agent Skills specification](https://agentskills.io/specification)
- `name` (required): 1-64 characters, lowercase `a-z`, `0-9` and hyphens, no leading or trailing hyphen, no `--`, must match the parent directory name. — [Agent Skills specification](https://agentskills.io/specification)
- `description` (required): 1-1024 characters, should say what the skill does and when to use it. — [Agent Skills specification](https://agentskills.io/specification)
- Optional: `license`; `compatibility` (max 500 characters); `metadata` (string-to-string map); `allowed-tools` (space-separated, experimental, support varies). — [Agent Skills specification](https://agentskills.io/specification)
- Progressive disclosure: metadata about 100 tokens loaded at startup; SKILL.md body recommended under 5000 tokens, loaded on activation; resources loaded as needed. Keep SKILL.md under 500 lines and file references one level deep, relative to the skill root. — [Agent Skills specification](https://agentskills.io/specification)
- Validation: `skills-ref validate ./my-skill`. — [Agent Skills specification](https://agentskills.io/specification)
- The spec does not mandate where skill directories live. `.agents/skills/` (project) and `~/.agents/skills/` (user) are described as a widely adopted convention for cross-client sharing; some implementations also scan `.claude/skills/` for compatibility. — [Agent Skills: adding skills support](https://agentskills.io/client-implementation/adding-skills-support.md)
- Convention: project-level skills override user-level skills. Clients are advised to gate project-level skills on a folder-trust check and to validate leniently (warn but load when the name mismatches the directory; skip when the description is missing). — [Agent Skills: adding skills support](https://agentskills.io/client-implementation/adding-skills-support.md)
- Malformed YAML warning: unquoted values containing colons (for example `description: Use this skill when: ...`) break strict parsers. — [Agent Skills: adding skills support](https://agentskills.io/client-implementation/adding-skills-support.md)
- Codex scans `$CWD/.agents/skills`, each parent up to `$REPO_ROOT/.agents/skills`, `$HOME/.agents/skills`, `/etc/codex/skills`, plus bundled system skills. It follows symlinked skill folders. — [Codex skills](https://learn.chatgpt.com/docs/build-skills)
- Codex extras: optional `agents/openai.yaml` (`interface`, `policy.allow_implicit_invocation`, `dependencies.tools`); invoke with `$skill-name` or `/skills`; disable through `[[skills.config]]` in `~/.codex/config.toml`. — [Codex skills](https://learn.chatgpt.com/docs/build-skills)
- Claude Code scans `~/.claude/skills/<skill-name>/SKILL.md`, `.claude/skills/<skill-name>/SKILL.md` (and every parent up to the repo root), nested `<subdir>/.claude/skills/`, plugin `skills/`, and enterprise locations. The page does not mention `.agents/skills`. — [Claude Code skills](https://code.claude.com/docs/en/skills)
- Claude Code says its skills follow the Agent Skills open standard and adds fields such as `when_to_use`, `argument-hint`, `disable-model-invocation`, `user-invocable`, `model`, `context`, `agent`, `hooks`, `paths`. The listing truncates `description` plus `when_to_use` at 1,536 characters. Custom commands in `.claude/commands/` have been merged into skills. — [Claude Code skills](https://code.claude.com/docs/en/skills)
- Gemini CLI and Antigravity skill paths: see section 1. — [geminicli.com skills page](https://geminicli.com/docs/cli/skills/); [Antigravity skills](https://antigravity.google/docs/skills/)
- Cross-agent installer: `npx skills add <owner>/<repo>` (Node.js 22.20 or later), `-a <agent>` to target an agent, `-g` for global, `npx skills find`, lock file `skills-lock.json`; skills.sh is the discovery directory. The README says it supports OpenCode, Claude Code, Codex, Cursor and 75 more. — [vercel-labs/skills](https://github.com/vercel-labs/skills)
- Installer path table (secondary source for other vendors' paths): project path `.agents/skills/` for Universal, Codex, Gemini CLI, Antigravity, Cursor, GitHub Copilot, OpenCode, Amp, Goose, Cline; `.claude/skills/` for Claude Code; `.windsurf/skills/` for Windsurf; `.roo/skills/` for Roo Code. — [vercel-labs/skills docs/agents.md](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)

### Inferences
- A portable skill uses only `name` and `description` (plus `license`/`metadata` if wanted), keeps the directory name equal to `name`, quotes any description containing a colon, and stays within 1024 characters. Tool-specific behaviour goes in separate files (`agents/openai.yaml` for Codex) or is omitted, because Claude-only frontmatter fields are outside the six-field spec.
- One canonical skills directory is possible for every target except Claude Code: put skills in `.agents/skills/` and give Claude Code an adapter (a `.claude/skills` symlink or junction to `.agents/skills`, or a copy step). Claude's docs do not document `.agents/skills` scanning.
- Codex, Claude Code and Antigravity scan skills in parent directories up to the repo root (the Gemini CLI skills page does not say whether it does), so in a multi-project parent directory that is itself not a Git repo, skills must be installed per project (or at user level).
- Custom commands are converging on skills: Claude Code merged commands into skills, Antigravity converts legacy commands and workflows to skills, and Codex prompts migrate to skills. A harness should ship skills, not per-tool command files.

### Gaps
- The agentskills.io client showcase page rendered no client names in the fetch, so the official adopter list is `UNVERIFIED`.
- Governance of the Agent Skills standard (who maintains it, whether it sits under AAIF) was not found on any fetched page.
- `.github/skills` and `.codex/skills` as scan locations were not confirmed: Codex docs list only `.agents/skills` paths, while the Antigravity migration page refers to `~/.codex/skills/*/SKILL.md` as a Codex source. Copilot's skill directories were not fetched. `UNVERIFIED`.
- The installer's symlink-versus-copy behaviour and `--copy` flag were not on the fetched pages.

## 5. Model Context Protocol config portability

### Takeaway
None of the fetched vendor pages documents a shared client config file, and the modelcontextprotocol.io index lists no page defining one: every tool keeps its own file, format and key names, so MCP server definitions must be generated per tool from one source. The JSON `mcpServers` map with `command`/`args`/`env` is the nearest thing to a shared shape for stdio servers, but remote-server keys differ between tools.

### Cited Findings
- Claude Code: project scope `.mcp.json` in the project root (shared via version control); local and user scopes in `~/.claude.json`. Precedence: local, project, user, plugin, connectors. — [Claude Code MCP docs](https://code.claude.com/docs/en/mcp)
- Claude Code `.mcp.json` shape: `mcpServers.<name>` with `command`, `args`, `env` for stdio, or `"type": "http"` with `url` and `headers`. `"type": "sse"` is deprecated. An entry with `url` but no `type` is treated as stdio and skipped. Expansion `${VAR}` and `${VAR:-default}`. Interactive sessions prompt before using project servers. — [Claude Code MCP docs](https://code.claude.com/docs/en/mcp)
- Codex: `~/.codex/config.toml`, and project `.codex/config.toml` only in trusted projects. Tables `[mcp_servers.<server-name>]` with `command`, `args`, `env`, `env_vars`, `cwd` (stdio) or `url`, `bearer_token_env_var`, `http_headers`, `env_http_headers` (streamable HTTP), plus `startup_timeout_sec` (default 10), `tool_timeout_sec` (default 60), `enabled`, `enabled_tools`, `disabled_tools`. CLI: `codex mcp add <server-name> --env VAR=VALUE -- <command>`. — [Codex MCP docs](https://learn.chatgpt.com/docs/extend/mcp)
- Codex docs mention `.mcp.json` only for plugin-provided servers; they do not say Codex reads a project `.mcp.json`. — [Codex MCP docs](https://learn.chatgpt.com/docs/extend/mcp)
- Gemini CLI: `mcpServers.<SERVER_NAME>` inside `settings.json`, with `command`, `args`, `env`, `cwd`, `url` (SSE), `httpUrl` (streamable HTTP), `headers`, `timeout`, `trust`, `includeTools`, `excludeTools`. Tools are exposed as `mcp_<alias>_<tool>`; avoid underscores in aliases. — [geminicli.com configuration reference](https://geminicli.com/docs/reference/configuration/)
- Antigravity: `<workspace>/.agents/mcp_config.json`, `~/.gemini/config/mcp_config.json` (global) and `<plugin-root>/mcp_config.json`; `mcpServers` map where each entry has `command` (stdio) or `serverUrl` (remote). The docs say `url` also works; `httpUrl` and `sseUrl` are not supported. Remote servers must use Streamable HTTP. Other keys: `args`, `env`, `cwd`, `headers`, `disabled`, `enabledTools`, `disabledTools`, `timeoutSeconds`. — [Antigravity MCP docs](https://antigravity.google/docs/mcp/)
- The modelcontextprotocol.io documentation index lists MCP Registry pages (publishing, package types, versioning) but no page defining a standard client configuration file. — [modelcontextprotocol.io llms.txt](https://modelcontextprotocol.io/llms.txt)
- Antigravity's importers convert Codex `[mcp_servers.<name>]` and Claude `~/.claude.json` / `<workspace>/.mcp.json` into `mcp_config.json`; legacy SSE servers must be switched to Streamable HTTP or bridged with `npx -y mcp-remote <url>`. — [Antigravity: migrate from Codex](https://antigravity.google/docs/migration/codex/); [Antigravity: migrate from Claude Code](https://antigravity.google/docs/migration/claude-code/)

### Inferences
- Remote URL key by tool: Claude Code `url` plus a required `type`, Codex `url`, Gemini CLI `httpUrl` (streamable HTTP) or `url` (SSE), Antigravity `serverUrl` (or `url`). The bare word `url` therefore means different transports in different tools. Stdio definitions are the most portable; a harness should prefer stdio servers or generate each file.
- MCP tool naming differs too (`mcp__<server>__<tool>` in Claude Code, `mcp_<server>_<tool>` in Gemini CLI), which matters for any hook matcher or permission rule that names MCP tools.
- Project MCP config is trust-gated everywhere (Codex trusted project, Claude approval prompt, Gemini trusted folder), so an AI-run installer cannot assume project MCP servers are live after writing the file.

### Gaps
- Only the modelcontextprotocol.io index was fetched, not the registry pages; whether the registry's server manifest could serve as a neutral source for generating client configs is `UNVERIFIED`.
- Cursor (`.cursor/mcp.json`) and Copilot MCP config paths were not fetched. `UNVERIFIED`.

## 6. Hooks portability

### Takeaway
None of the fetched vendor pages documents a shared hook format. Claude Code, Codex and Antigravity share a family resemblance (`PreToolUse`/`PostToolUse`/`SessionStart`/`Stop`, JSON on stdin, exit code 2 blocks), but config file, schema, tool names, payload casing and timeout units differ, so hooks need thin per-tool adapters around one shared script.

### Cited Findings
- Claude Code: 35 events including `SessionStart`, `UserPromptSubmit`, `PreToolUse`, `PermissionRequest`, `PostToolUse`, `Stop`, `SubagentStop`, `PreCompact`, `SessionEnd`. Config in `~/.claude/settings.json`, `.claude/settings.json`, `.claude/settings.local.json`, plugin `hooks/hooks.json`, skill or subagent frontmatter. Handler types `command`, `http`, `mcp_tool`, `prompt`, `agent`. — [Claude Code hooks reference](https://code.claude.com/docs/en/hooks)
- Claude Code contract: stdin fields `session_id`, `transcript_path`, `cwd`, `hook_event_name`, `tool_name`, `tool_input`; exit 0 success, exit 2 blocking error with stderr as reason, other codes non-blocking; `hookSpecificOutput.permissionDecision` for `PreToolUse`; env `CLAUDE_PROJECT_DIR`; command timeout default 600 seconds. — [Claude Code hooks reference](https://code.claude.com/docs/en/hooks)
- Codex: hooks are on by default (`[features] hooks = false` disables). Config in `~/.codex/hooks.json`, project `.codex/hooks.json` (trusted projects), inline `[hooks]` in `config.toml`, plugin `hooks/hooks.json`, system `/etc/codex/hooks.json` or `%ProgramData%\OpenAI\Codex\hooks.json`. — [Codex hooks](https://learn.chatgpt.com/docs/hooks)
- Codex events (14): `SessionStart`, `SessionEnd`, `SubagentStart`, `UserPromptSubmit`, `PreToolUse`, `PermissionRequest`, `PostToolUse`, `PreModelRequest`, `PostModelRequest`, `PreCompact`, `PostCompact`, `SubagentStop`, `Stop`, `Interrupt`. Handlers `command` and `mcp_tool`; `prompt` and `agent` are parsed but skipped. — [Codex hooks](https://learn.chatgpt.com/docs/hooks)
- Codex contract: stdin `session_id`, `transcript_path`, `cwd`, `hook_event_name`, `model`; exit 2 blocks with stderr reason; `hookSpecificOutput.permissionDecision`. Non-managed hooks must be reviewed and trusted (by hash, via `/hooks`) before they run. `commandWindows` is a Windows-only override. Codex sets `CLAUDE_PLUGIN_ROOT` and `CLAUDE_PLUGIN_DATA` for compatibility with existing plugin hooks. — [Codex hooks](https://learn.chatgpt.com/docs/hooks)
- Gemini CLI: 11 events with different names (`BeforeTool`, `AfterTool`, `BeforeAgent`, `AfterAgent`, ...), config in `settings.json`, exit 2 blocks. — [geminicli.com hooks reference](https://geminicli.com/docs/hooks/reference/)
- Antigravity: `.agents/hooks.json`, events `SessionStart`, `PreToolUse`, `PostToolUse`, `PreInvocation`, `PostInvocation`, `Stop`, camelCase payload, `decision` output. — [Antigravity hooks](https://antigravity.google/docs/hooks/)
- Cursor-lineage docs (page now titled for "Grok Build", still using `.cursor/` paths): `<project-root>/.cursor/hooks.json` and `~/.cursor/hooks.json` with required `"version": 1`; events include `sessionStart`, `preToolUse`, `postToolUse`, `beforeShellExecution`, `afterFileEdit`, `beforeSubmitPrompt`, `stop`; exit 2 blocks; `failClosed` option. The page says it supports loading hooks from third-party tools like Claude Code and provides `CLAUDE_PROJECT_DIR` as an alias. — [docs.grok.com hooks (redirect target of cursor.com/docs/agent/hooks)](https://docs.grok.com/build/agents-window/hooks)
- GitHub Copilot: `.github/hooks/*.json` (CLI and cloud agent) with `"version": 1`; events `sessionStart`, `sessionEnd`, `userPromptSubmitted`, `preToolUse`, `postToolUse`, `agentStop`, `subagentStop`, `errorOccurred`, `preCompact` and others; command keys `bash`, `powershell`, `command`. PascalCase event names select a VS Code-compatible payload. Exit 2 denies on `preToolUse`; timeouts are always fail-open; the cloud agent ignores `powershell`. — [GitHub Docs: hooks configuration](https://docs.github.com/en/copilot/reference/hooks-configuration)
- Antigravity's Claude plugin importer translates supported hook events and tool matchers into `hooks.json`, but user-level Claude hooks in `~/.claude/settings.json` must be recreated manually. — [Antigravity: migrate from Claude Code](https://antigravity.google/docs/migration/claude-code/)

### Inferences
- Cross-tool event mapping (inferred from the pages above, not stated by any vendor):

| Purpose | Claude Code | Codex | Gemini CLI | Antigravity | Cursor-lineage | Copilot CLI |
|---|---|---|---|---|---|---|
| Before a tool call | `PreToolUse` | `PreToolUse` | `BeforeTool` | `PreToolUse` | `preToolUse` | `preToolUse` |
| After a tool call | `PostToolUse` | `PostToolUse` | `AfterTool` | `PostToolUse` | `postToolUse` | `postToolUse` |
| Session start | `SessionStart` | `SessionStart` | `SessionStart` | `SessionStart` | `sessionStart` | `sessionStart` |
| Prompt submitted | `UserPromptSubmit` | `UserPromptSubmit` | `BeforeAgent` | `PreInvocation` | `beforeSubmitPrompt` | `userPromptSubmitted` |
| Agent about to finish | `Stop` | `Stop` | `AfterAgent` | `Stop` | `stop` | `agentStop` |

- Lowest common denominator across all six: a command handler that receives JSON on stdin, with "exit 2 blocks" before a tool call (documented for Claude Code, Codex, Gemini CLI, Cursor-lineage and Copilot; not documented for Antigravity). Tool names in matchers are not portable (`Bash` vs `run_shell_command` vs `run_command` vs `apply_patch`).
- The only "run verification before finishing" gate present everywhere is the stop-type event, and its blocking semantics differ. The portable design is one repo script (for example `scripts/verify`) that is (a) named in AGENTS.md as the required check, (b) called by each tool's stop or post-edit hook through a few lines of adapter config, and (c) enforced again by a Git pre-commit hook and CI, which do not depend on any agent.
- Hooks are trust-gated in Codex (hash review) and in project settings elsewhere, so an AI installer can write hook config but cannot make it active without a human trust step. The Git/CI layer is the only enforcement that works unattended.
- Windows needs explicit handling: Codex has `commandWindows`, Copilot has `powershell`, and others run a single command string.

### Gaps
- No vendor-neutral hook specification was found; absence is based on the fetched vendor pages, not on an exhaustive search.
- The Cursor-lineage "Third Party Hooks" reference page was not fetched, so exactly which Claude Code hook files it loads is `UNVERIFIED`.
- The relationship between Cursor and "Grok Build" is not explained on the fetched pages; only the redirect and the shared `.cursor/` paths were observed. `UNVERIFIED`.

## 7. Comparison table by tool

### Takeaway
Root `AGENTS.md` plus `.agents/skills/` covers Codex and Antigravity without adapters per their own docs (Copilot and the Cursor lineage read `AGENTS.md` per their docs, but their `.agents/skills/` support rests on a third-party installer table); Claude Code needs a skills bridge and care around `CLAUDE.md`; project config, hooks, subagents and MCP are tool-specific everywhere.

### Cited Findings

| Tool | Instruction file and discovery | Project config | Skills path (project) | Hooks | Subagents | Custom commands | Ignore file |
|---|---|---|---|---|---|---|---|
| OpenAI Codex | `AGENTS.md` (`AGENTS.override.md` first); `~/.codex/` then root-to-cwd, one file per directory; 32 KiB cap; root = `.git` or `project_root_markers` | `.codex/config.toml` (trusted projects, root-to-cwd, nearest wins) | `.agents/skills/` cwd up to repo root; `~/.agents/skills` | `.codex/hooks.json` or `[hooks]`; 14 events; trust by hash | `.codex/agents/*.toml`, `~/.codex/agents/` | No dedicated page; skills via `$name` | Not found in docs nav |
| Claude Code | `CLAUDE.md`, `.claude/CLAUDE.md`, `CLAUDE.local.md`, `.claude/rules/`; `AGENTS.md` only when no `CLAUDE.md` (v2.1.277+); ancestors at launch, subdirectories on demand | `.claude/settings.json`, `.claude/settings.local.json` | `.claude/skills/` up to repo root | `settings.json` `hooks`; 35 events | `.claude/agents/*.md` | `.claude/commands/` merged into skills | Not fetched |
| Gemini CLI (legacy) | `GEMINI.md`; `~/.gemini/GEMINI.md`, workspace and parents, JIT in accessed directories; `context.fileName` to add `AGENTS.md` | `.gemini/settings.json` | `.agents/skills/` then `.gemini/skills/` | `settings.json` `hooks`; 11 events | `.gemini/agents/*.md` | `.gemini/commands/*.toml` | `.geminiignore` |
| Antigravity (`agy`) | `AGENTS.md`, `GEMINI.md`, `.agents/rules/*.md`; workspace folder up to `.git` root; no subfolders; 24,000 bytes per file | `.agents/` folder (`hooks.json`, `mcp_config.json`, manifests) | `.agents/skills/` up to repo root | `.agents/hooks.json`; 6 events | `.agents/agents/<name>.md` | Skills as slash commands | Not fetched |
| Cursor lineage | `.cursor/rules/*.mdc` (`alwaysApply`, `globs`, `description`); `AGENTS.md` root and nested; rules under 500 lines | `.cursor/` | `.agents/skills/` (installer table only) | `.cursor/hooks.json`, `"version": 1` | Not fetched | Not fetched | Not fetched |
| GitHub Copilot | `.github/copilot-instructions.md`; `.github/instructions/**/*.instructions.md` (`applyTo`); `AGENTS.md` nearest wins; root `CLAUDE.md` or `GEMINI.md` | `.github/` | `.agents/skills/` (installer table only) | `.github/hooks/*.json`, `"version": 1` | Not fetched | Not fetched | Not fetched |

Sources per row:
- Codex — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md); [advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced); [skills](https://learn.chatgpt.com/docs/build-skills); [hooks](https://learn.chatgpt.com/docs/hooks); [subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents)
- Claude Code — [memory](https://code.claude.com/docs/en/memory); [skills](https://code.claude.com/docs/en/skills); [hooks](https://code.claude.com/docs/en/hooks); [subagents](https://code.claude.com/docs/en/sub-agents)
- Gemini CLI — [GEMINI.md](https://geminicli.com/docs/cli/gemini-md/); [configuration](https://geminicli.com/docs/reference/configuration/); [skills](https://geminicli.com/docs/cli/skills/); [hooks](https://geminicli.com/docs/hooks/reference/); [subagents](https://geminicli.com/docs/core/subagents/); [custom commands](https://geminicli.com/docs/cli/custom-commands/); [.geminiignore](https://geminicli.com/docs/cli/gemini-ignore/)
- Antigravity — [customization discovery](https://antigravity.google/docs/customization-discovery/); [rules](https://antigravity.google/docs/rules/); [skills](https://antigravity.google/docs/skills/); [hooks](https://antigravity.google/docs/hooks/)
- Cursor lineage — [rules](https://docs.grok.com/build/agents-window/rules); [hooks](https://docs.grok.com/build/agents-window/hooks); skills path from [vercel-labs/skills docs/agents.md](https://github.com/vercel-labs/skills/blob/main/docs/agents.md) (secondary)
- GitHub Copilot — [repository instructions](https://docs.github.com/en/copilot/how-tos/configure-custom-instructions/add-repository-instructions); [custom instructions support](https://docs.github.com/en/copilot/reference/custom-instructions-support); [hooks configuration](https://docs.github.com/en/copilot/reference/hooks-configuration); skills path from [vercel-labs/skills docs/agents.md](https://github.com/vercel-labs/skills/blob/main/docs/agents.md) (secondary)

Additional subagent format facts:
- Codex custom agents are TOML with required `name`, `description`, `developer_instructions`; built-ins `default`, `worker`, `explorer`. — [Codex subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents)
- Claude Code subagents are Markdown with YAML frontmatter (`name`, `description` required; `tools`, `model`, and others optional). — [Claude Code subagents](https://code.claude.com/docs/en/sub-agents)

### Inferences
- Portable without adapters: root `AGENTS.md`; `.agents/skills/<name>/SKILL.md` with spec-only frontmatter; plain docs and scripts referenced from both.
- Needs a thin adapter per tool: Claude skills path; legacy Gemini CLI `context.fileName`; MCP server files; hook config; subagent definitions (TOML for Codex, Markdown frontmatter for Claude Code, Gemini CLI and Antigravity, each with different fields).
- Not portable at all: permission and sandbox settings, ignore files, model settings.
- Subagent definitions share only "name, description, prompt body"; a harness can keep one neutral role description per agent and generate each tool's file.

### Gaps
- Cells marked "Not fetched" are `UNVERIFIED`. Codex ignore-file and custom-prompt behaviour had no page in the docs navigation.
- Skills paths for Cursor and Copilot come from a third-party installer's table, not vendor docs.

## 8. Other vendor guidance and research on instruction-file effectiveness

### Takeaway
The one study fetched (arXiv 2602.11988; search results list it on the ICLR 2026 virtual site, which was not fetched) finds context files do not reliably raise task success and add roughly 20% cost, because agents follow them and do extra work. The practical consequence, echoed by vendor length limits, is a short root file holding only non-obvious, project-specific requirements, with everything else in on-demand skills and docs.

### Cited Findings
- "Evaluating AGENTS.md: Are Repository-Level Context Files Helpful for Coding Agents?" by Gloaguen, Mündler-Sasahara, Müller, Raychev and Vechev; arXiv v1 2026-02-12, v3 2026-09-29. — [arXiv 2602.11988](https://arxiv.org/abs/2602.11988)
- The abstract reports that context files generally do not improve task success while raising inference cost by over 20% on average, that agents follow the instructions well, and that repository overviews do not help. — [arXiv 2602.11988](https://arxiv.org/abs/2602.11988)
- Setup as reported from the HTML version: Claude Code with Sonnet-4.5, Codex with GPT-5.2 and GPT-5.1 mini, Qwen Code with Qwen3-30B-coder; SWE-bench Lite (300 tasks, 11 repositories) with LLM-generated files, and a second benchmark of 138 instances from 12 repositories with developer-committed files (the fetch named it "CTXbench"). — [arXiv 2602.11988 HTML](https://arxiv.org/html/2602.11988)
- Reported effects: LLM-generated files about -0.5 points (SWE-bench Lite) and about -2 points (second benchmark), not significant; developer-written files about +2.4 points, not significant; cost up about 20-23% for LLM-generated files and up to 19% for developer-written files. — [arXiv 2602.11988 HTML](https://arxiv.org/html/2602.11988)
- When all other documentation was removed, LLM-generated files improved performance by about 2.7% on average. Mentioning a tool raised its use sharply (`uv` 1.6 times per instance against under 0.01). — [arXiv 2602.11988 HTML](https://arxiv.org/html/2602.11988)
- Authors' recommendations: omit LLM-generated context files for now; human-written files should contain only what the README lacks, such as specific conventions or non-functional requirements; evaluate any context file before adoption. — [arXiv 2602.11988 HTML](https://arxiv.org/html/2602.11988)
- Vendor length guidance: Claude Code under 200 lines per CLAUDE.md; Cursor-lineage rules under 500 lines; Agent Skills SKILL.md under 500 lines and under 5000 tokens; Codex 32 KiB combined cap; Antigravity 24,000 bytes per rule file and a 20,000-token always-on budget. — [Claude Code memory docs](https://code.claude.com/docs/en/memory); [docs.grok.com rules](https://docs.grok.com/build/agents-window/rules); [Agent Skills specification](https://agentskills.io/specification); [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md); [Antigravity rules](https://antigravity.google/docs/rules/)
- GitHub Copilot instruction types: repository-wide `.github/copilot-instructions.md`; path-specific `.github/instructions/**/*.instructions.md` with `applyTo` globs and optional `excludeAgent` (`"code-review"` or `"cloud-agent"`); agent files `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`. Priority: personal, then repository, then organisation; all applicable sets are sent. — [GitHub Docs: repository instructions](https://docs.github.com/en/copilot/how-tos/configure-custom-instructions/add-repository-instructions)
- Copilot surface support: Copilot CLI and the cloud agent read repository-wide, path-specific and agent files (`AGENTS.md`, `CLAUDE.md`, `GEMINI.md`); VS Code Copilot Chat reads `AGENTS.md` only among agent files; code review also reads `REVIEW.md`. Copilot CLI personal instructions: `~/.copilot/copilot-instructions.md`. — [GitHub Docs: custom instructions support](https://docs.github.com/en/copilot/reference/custom-instructions-support)
- Cursor-lineage rules: `.cursor/rules/*.mdc` with `alwaysApply`, `globs`, `description`; plain `.md` files there are ignored in the Agents Window; nested `AGENTS.md` combine with parents and the more specific wins; precedence Team, Project, User. The terminal UI reads `*.md` from `.grok/rules/`, `.cursor/rules/` and `.claude/rules/`. — [docs.grok.com rules](https://docs.grok.com/build/agents-window/rules)
- Claude Code offers `/doctor prompt-audit` covering CLAUDE.md, AGENTS.md, rules, skills, commands and subagents. — [Claude Code memory docs](https://code.claude.com/docs/en/memory)

### Inferences
- The research and the vendor limits point the same way: keep the always-loaded file minimal (commands to build, test and verify; non-standard conventions; hard constraints) and omit repository overviews and anything already in the README.
- A harness installed by an AI is at particular risk of the paper's negative case, an LLM-generated context file that duplicates existing docs. The installer should be instructed to write only verified, project-specific facts and to leave the file near-empty for an empty folder.
- Because agents follow context files faithfully, every instruction in the core file has a recurring cost on every task; optional workflows belong in skills, which load only on a matching task.
- Path-scoped instructions exist in three incompatible forms (Copilot `applyTo`, Cursor `globs`, Antigravity `trigger: glob`, plus Claude `paths`); nested `AGENTS.md` is the only tool-neutral way to scope instructions to a directory, and Antigravity does not load it below the launch folder.

### Gaps
- The benchmark name and some figures come from a summariser's reading of the v3 HTML; the fetch itself noted an internal inconsistency (a 7% margin in the introduction against roughly 4 points in the results) and said three agents but "four coding agents" in the conclusion. Check the paper directly before quoting numbers.
- No other empirical studies of instruction-file effectiveness or recommended length were fetched; this section rests on one paper.
- Copilot custom agents, Cursor `.cursorrules` legacy status and Windsurf rules were not fetched. `UNVERIFIED`.
