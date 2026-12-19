# OpenAI "harness engineering" guidance and the OpenAI Codex configuration surface (state as of 2026-12-11)

Reading notes that apply to the whole file:

- All pages were fetched live on 2026-12-11. Latest Codex CLI on the changelog that day: 0.177.1 — [Codex changelog](https://learn.chatgpt.com/docs/changelog).
- Every `developers.openai.com/codex/*` URL tried returned `308 Permanent Redirect` to `learn.chatgpt.com/...`. Links below point at the page actually fetched.
- Page content reached me through a fetch summariser that often paraphrased. Text in quotation marks came back quoted; everything else is paraphrase. File names, paths, config keys and event names are as the summariser reported them. Nothing was executed against a Codex install, so all behaviour claims are documentation claims (`UNVERIFIED` by execution).
- Items marked `UNVERIFIED` were not confirmed on a fetched page.

## 1. What does OpenAI's "Harness engineering: leveraging Codex in an agent-first world" article recommend?

### Takeaway
The article's core recipe is: a short AGENTS.md (about 100 lines) that acts as a table of contents into a structured, versioned `docs/` directory that is the system of record, plus mechanical enforcement (custom linters, structural tests, CI doc checks) and recurring cleanup agents. Humans design the environment and state intent; agents write, review and merge the code.

### Cited Findings

Metadata and scale
- Published February 11, 2026, under Engineering, by Ryan Lopopolo (Member of the Technical Staff); acknowledgements to Victor Zhu and Zach Brock — [Harness engineering](https://openai.com/index/harness-engineering/).
- Reported numbers: zero manually written lines of code; about five months from the first commit in late August 2025; on the order of a million lines of code; roughly 1,500 merged PRs; team grew from three to seven engineers; average 3.5 PRs per engineer per day; built in an estimated one-tenth of the hand-coding time; used internally by hundreds of users — [Harness engineering](https://openai.com/index/harness-engineering/).
- Role split: "Humans steer. Agents execute." Engineers design environments, specify intent and build feedback loops; they prioritise work, turn user feedback into acceptance criteria and validate outcomes — [Harness engineering](https://openai.com/index/harness-engineering/).

AGENTS.md as a map
- The team tried one big AGENTS.md and it failed. Stated reasons: "Context is a scarce resource."; "When everything is “important,” nothing is."; "It rots instantly."; "A single blob doesn’t lend itself to mechanical checks" — [Harness engineering](https://openai.com/index/harness-engineering/).
- Conclusion: "give Codex a map, not a 1,000-page instruction manual." AGENTS.md is "the table of contents", "roughly 100 lines", injected into context — [Harness engineering](https://openai.com/index/harness-engineering/).
- Progressive disclosure: agents "start with a small, stable entry point and are taught where to look next" — [Harness engineering](https://openai.com/index/harness-engineering/).

docs/ as system of record — folder layout shown in the article (as returned by the fetch)

```
AGENTS.md
ARCHITECTURE.md
docs/
├── design-docs/
│   ├── index.md
│   ├── core-beliefs.md
│   └── ...
├── exec-plans/
│   ├── active/
│   ├── completed/
│   └── tech-debt-tracker.md
├── generated/
│   └── db-schema.md
├── product-specs/
│   ├── index.md
│   ├── new-user-onboarding.md
│   └── ...
├── references/
│   ├── design-system-reference-llms.txt
│   ├── nixpacks-llms.txt
│   ├── uv-llms.txt
│   └── ...
├── DESIGN.md
├── FRONTEND.md
├── PLANS.md
├── PRODUCT_SENSE.md
├── QUALITY_SCORE.md
├── RELIABILITY.md
└── SECURITY.md
```
— [Harness engineering](https://openai.com/index/harness-engineering/)

- The knowledge base is "a structured `docs/` directory treated as the system of record." — [Harness engineering](https://openai.com/index/harness-engineering/).
- Design docs are indexed, carry verification status, and include "a set of core beliefs that define agent-first operating principles" (`core-beliefs.md`). `ARCHITECTURE.md` maps domains and layering. The quality document "grades each product domain and architectural layer, tracking gaps over time" — [Harness engineering](https://openai.com/index/harness-engineering/).
- Docs are checked mechanically: "Dedicated linters and CI jobs validate that the knowledge base is up to date, cross-linked, and structured correctly." — [Harness engineering](https://openai.com/index/harness-engineering/).

Plans
- "Plans are treated as first-class artifacts." Small changes use lightweight, ephemeral plans; complex work uses execution plans with progress and decision logs, checked into the repo — [Harness engineering](https://openai.com/index/harness-engineering/).
- Active plans, completed plans and known technical debt are "all versioned and co-located", so agents do not depend on external context — [Harness engineering](https://openai.com/index/harness-engineering/).

Agent legibility
- Goal: an agent can "reason about the full business domain directly from the repository itself." Knowledge that lives in chat threads or people's heads is effectively invisible to the agent — [Harness engineering](https://openai.com/index/harness-engineering/).
- The team favoured boring, inspectable dependencies and sometimes reimplemented small utilities in-house (example: a map-with-concurrency helper with 100% test coverage) — [Harness engineering](https://openai.com/index/harness-engineering/).
- Application legibility: the app boots per git worktree so Codex can run one instance per change; Chrome DevTools Protocol is wired into the agent runtime (DOM snapshots, screenshots, navigation, with skills written for these); each worktree gets an ephemeral observability stack and agents query logs with LogQL and metrics with PromQL — [Harness engineering](https://openai.com/index/harness-engineering/).
- "Codex uses our standard development tools directly (gh, local scripts, and repository-embedded skills)." — [Harness engineering](https://openai.com/index/harness-engineering/).
- Single Codex runs often work on one task for "upwards of six hours" — [Harness engineering](https://openai.com/index/harness-engineering/).

Architecture and enforcement
- Each business domain has fixed layers with dependencies allowed only forward: "Types → Config → Repo → Service → Runtime → UI." Cross-cutting concerns (auth, connectors, telemetry, feature flags) enter through one explicit interface, Providers; anything else is disallowed — [Harness engineering](https://openai.com/index/harness-engineering/).
- Constraints are enforced by "custom linters and structural tests", which the agents also wrote — [Harness engineering](https://openai.com/index/harness-engineering/).
- "Taste invariants" checked by lints: structured logging, naming conventions for schemas and types, file size limits, reliability requirements. Lint error messages are written to "inject remediation instructions into agent context" — [Harness engineering](https://openai.com/index/harness-engineering/).
- Enforce invariants, not implementations: data must be parsed at boundaries, but the library is not mandated. Principle: "enforce boundaries centrally, allow autonomy locally." — [Harness engineering](https://openai.com/index/harness-engineering/).

Golden principles and garbage collection
- "Golden principles" are opinionated, mechanical rules encoded in the repo (example: prefer shared utility packages over hand-rolled helpers) — [Harness engineering](https://openai.com/index/harness-engineering/).
- Before this, humans spent every Friday (20% of the week) cleaning up "AI slop", which did not scale — [Harness engineering](https://openai.com/index/harness-engineering/).
- Now background Codex tasks scan for deviations, update quality grades and open targeted refactoring PRs, often automerged. The article calls this "garbage collection" — [Harness engineering](https://openai.com/index/harness-engineering/).
- A recurring "doc-gardening" agent scans for stale documentation and opens fix-up PRs — [Harness engineering](https://openai.com/index/harness-engineering/).
- "Technical debt is like a high-interest loan:" pay it down continuously, not in bursts — [Harness engineering](https://openai.com/index/harness-engineering/).

Review, throughput and merge philosophy
- Codex reviews its own changes, requests further agent reviews locally and in the cloud, and will "iterate in a loop until all agent reviewers are satisfied" (reportedly called a "Ralph Wiggum Loop" in the article; the term was not returned as a direct quote) — [Harness engineering](https://openai.com/index/harness-engineering/).
- "Over time, we’ve pushed almost all review effort towards being handled agent-to-agent." "Humans may review pull requests, but aren’t required to." — [Harness engineering](https://openai.com/index/harness-engineering/).
- Minimal blocking merge gates, short-lived PRs, flaky tests usually handled by rerun: "corrections are cheap, and waiting is expensive". The article says this would be irresponsible at low throughput — [Harness engineering](https://openai.com/index/harness-engineering/).
- Autonomy: the repo "recently crossed a meaningful threshold where Codex can end-to-end drive a new feature" — from one prompt it can reproduce a bug, record video, implement and validate a fix, open a PR, respond to feedback, fix build failures and merge. The authors caution that this depends on this repo's tooling and may not generalise — [Harness engineering](https://openai.com/index/harness-engineering/).
- Open question the article states: "What we don’t yet know is how architectural coherence evolves over years in a fully agent-generated system." — [Harness engineering](https://openai.com/index/harness-engineering/).

### Inferences
- A generic harness package maps naturally onto: a short root `AGENTS.md`, an `ARCHITECTURE.md`, and a `docs/` tree with the sub-folders above. The article presents this as one team's layout, not a standard.
- The article puts as much weight on enforcement (linters, structural tests, CI doc checks, cleanup agents) as on documents. A harness that only installs markdown covers half of what is described.
- Lint messages that carry the fix instruction are the article's mechanism for getting rules into context at the moment they matter, without growing AGENTS.md.
- The loose merge gates are tied to very high agent throughput; the article itself warns against copying them at low throughput.

### Gaps
- The article does not publish the contents of `core-beliefs.md`, `QUALITY_SCORE.md`, `PLANS.md` or any linter source, so their internal format is unknown.
- "Evaluation harnesses" appear only in a list of agent-generated artifacts, with no detail.
- Follow-up OpenAI engineering posts on the Codex agent loop and the App Server were not fetched.

## 2. AGENTS.md in Codex: discovery order, precedence, root detection, limits, fallbacks, concatenation

### Takeaway
Codex builds one instruction chain per run: one global file from the Codex home, then at most one file per directory from the project root down to the current directory, concatenated root-first and capped at 32 KiB by default. Without a project root marker (default `.git`), only the current directory is checked.

### Cited Findings
- The chain is built once per run (in the TUI, usually once per launched session). There is no cache; restart Codex to pick up changes — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- Global scope: in the Codex home (`~/.codex` by default, or `CODEX_HOME`), Codex reads `AGENTS.override.md` if present, otherwise `AGENTS.md`. "Codex uses only the first non-empty file at this level." — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- Project scope: Codex starts at the project root (typically the Git root) and walks down to the current working directory. In each directory it checks, in order, `AGENTS.override.md`, then `AGENTS.md`, then names in `project_doc_fallback_filenames`, and includes at most one file per directory — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- If no project root is found (for example outside a Git repo), Codex checks only the current directory. The search stops at the current directory — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- Merge order: files are concatenated from the root down, separated by blank lines; files nearer the current directory come later and so override earlier guidance. Empty files are skipped — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- Size limit: Codex stops adding files once the combined size reaches `project_doc_max_bytes`, default 32 KiB. If truncated, raise the limit or split guidance across nested directories — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- Example config from the page:
  ```toml
  # ~/.codex/config.toml
  project_doc_fallback_filenames = ["TEAM_GUIDE.md", ".agents.md"]
  project_doc_max_bytes = 65536
  ```
  With it, each directory is checked as `AGENTS.override.md`, `AGENTS.md`, `TEAM_GUIDE.md`, `.agents.md`; other filenames are ignored — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- `CODEX_HOME` overrides the home used for global guidance, e.g. `CODEX_HOME=$(pwd)/.codex codex exec "List active instruction sources"` — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- Verification commands from the page: `codex --ask-for-approval never "Summarize the current instructions."`; `codex --cd subdir --ask-for-approval never "Show which instruction files are active."`; `codex -c log_dir=./.codex-log` writes `./.codex-log/codex-tui.log` — [AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).
- Project root detection: by default a directory containing `.git` is the project root, used for both `.codex/` layers and `AGENTS.md`. `project_root_markers = [".git", ".hg", ".sl"]` customises it. `project_root_markers = []` skips the parent search and treats the current working directory as the root — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).
- Config reference entries: `project_doc_max_bytes` (number), `project_doc_fallback_filenames` (array<string>), `project_root_markers` (array<string>) — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- Related instruction keys: `model_instructions_file` (path; replaces built-in instructions), `developer_instructions` (string; extra developer instructions injected into the session), `instructions` (reserved for future use) — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- The open AGENTS.md format: "A simple, open format for guiding coding agents."; "AGENTS.md is now stewarded by the Agentic AI Foundation under the Linux Foundation."; "The closest AGENTS.md to the edited file wins; explicit user chat prompts override everything."; "used by over 60k open-source projects" — [agents.md](https://agents.md/).
- agents.md suggested sections: project overview, build and test commands, code style, testing instructions, security considerations, plus commit/PR guidelines and deployment steps — [agents.md](https://agents.md/).
- Other tools: Aider uses `read: AGENTS.md` in `.aider.conf.yml`; Gemini CLI is pointed at AGENTS.md in `.gemini/settings.json` — [agents.md](https://agents.md/).

### Inferences
- Multi-project parent folder: if the parent has no `.git` and each project has its own, launching Codex inside a project never reads an AGENTS.md in the parent. Each project needs its own root `AGENTS.md`. If the parent is itself a repo and a child has no root marker of its own, the parent's AGENTS.md is prepended for that child.
- Empty folder with no `.git`: only the AGENTS.md in the current directory is read. Running `git init`, or adding a marker file named in `project_root_markers`, is what gives nested discovery.
- The 32 KiB cap applies to the combined chain, and Codex stops adding files at the cap, so what is lost is the tail, which is the most specific guidance. This is a second, mechanical reason to keep the root file short.
- Codex's rule (concatenate root-to-cwd) differs in wording from agents.md's rule (closest file to the edited file wins). In Codex, files below the launch directory are not loaded at all.
- `AGENTS.override.md` replaces `AGENTS.md` in the same directory; it does not merge with it. A harness should not ship one by default.

### Gaps
- For nested repos (a `.git` inside a parent that also has `.git`), the fetched pages do not say whether the nearest or the outermost marker is taken as the project root.
- The AGENTS.md page carries no dated change notes, so I could not date the current behaviour.
- Whether `project_root_markers` set in a project-level `.codex/config.toml` takes effect was not stated on the fetched pages.
- How Codex cloud and ChatGPT Work discover AGENTS.md was not covered on the fetched pages.
- The github.com/openai/codex repo docs were not fetched as a cross-check.

## 3. Codex config: user vs project config.toml, trusted projects, profiles, sandbox modes, approval policies

### Takeaway
Config layers from CLI flags down through trusted project `.codex/config.toml`, profile files, user `~/.codex/config.toml`, cloud-managed defaults and system config. Project `.codex/` layers (config, hooks, rules) load only for trusted projects, and several keys cannot be set at project level.

### Cited Findings
Precedence and locations
- Precedence, highest first: (1) CLI flags and `--config` overrides; (2) project `.codex/config.toml` files from project root down to the current directory, closest wins, trusted projects only; (3) profile files selected with `--profile`; (4) user `~/.codex/config.toml`; (5) cloud-managed `config.toml` defaults; (6) system `/etc/codex/config.toml` on Unix; (7) built-in defaults — [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic).
- Organisation `requirements.toml` policies are separate from these layers and constrain them. The CLI and IDE extension share the layers — [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic).
- If a project is untrusted, Codex skips project-scoped config, hooks and rules; user and system config still load, including user-level hooks and rules — [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic).
- `projects.<path>.trust_level` is `"trusted"` or `"untrusted"`; untrusted projects skip `.codex/` layers — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- Keys ignored in project config (startup warning): `openai_base_url`, `chatgpt_base_url`, `apps_mcp_product_sku`, `model_provider`, `model_providers`, `notify`, `profile`, `profiles`, `experimental_realtime_ws_base_url`, `otel` — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).
- Relative paths in a project config (example given: `model_instructions_file`) resolve relative to the `.codex/` folder holding that `config.toml` — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).

Profiles (recently changed)
- Profiles are separate files, `~/.codex/<profile-name>.config.toml`, selected with `--profile <profile-name>`, using top-level keys. Names may contain letters, numbers, hyphens and underscores — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).
- In Codex 0.134.0 and later, `[profiles.profile-name]` tables and the top-level `profile = "..."` selector are no longer supported — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).

Sandbox and approvals
- `sandbox_mode`: `read-only` | `workspace-write` | `danger-full-access`. Enforced at OS level: macOS Seatbelt, Linux `bwrap` plus `seccomp`, and Windows — [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security).
- `approval_policy`: `on-request` | `never` | `{ granular = {...} }`. `on-failure` is deprecated. `untrusted` is retired: "Codex and ChatGPT Work no longer support `approval_policy = "untrusted"`." For the stricter behaviour, omit `approval_policy` and set `trust_level = "untrusted"` for the project in `~/.codex/config.toml` — [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security); [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- Granular keys: `approval_policy.granular.sandbox_approval`, `.rules`, `.mcp_elicitations`, `.request_permissions`, `.skill_approval`. Setting one to `false` auto-rejects that category (fails closed) — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference); [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).
- `approvals_reviewer`: `user` | `auto_review`. With `auto_review`, a reviewer agent evaluates actions that already need approval, denies critical-risk actions and fails closed on errors — [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security).
- Defaults: version-controlled folders get `Auto` (`workspace-write` plus `on-request`); non-version-controlled folders get `read-only` — [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security).
- Protected paths that stay read-only (recursively) even under `workspace-write`: `.git`, `.codex`, `.agents`, `.aws` — [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security).
- `[sandbox_workspace_write]` keys: `writable_roots`, `network_access` (default `false`), `exclude_slash_tmp`, `exclude_tmpdir_env_var` — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- Permission profiles: `[permissions.<name>]` with `description`, `extends` (e.g. `":workspace"`), `filesystem` grants (`"read" | "write" | "deny"`), `network.*`, `workspace_roots.<path>`; selected by `default_permissions`, which must not be combined with `sandbox_mode` or `[sandbox_workspace_write]` — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- `--yolo` is an alias for `--dangerously-bypass-approvals-and-sandbox` (no sandbox, no approvals, "not recommended"). `Auto` equals `--sandbox workspace-write --ask-for-approval on-request` — [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security).

Windows
- `windows.sandbox`: `mxc | elevated | unelevated`. MXC is recommended where device and policy support it (`prefer_mxc = true` under `[features]`); `elevated` and `unelevated` are fallbacks. WSL2 uses the Linux sandbox; WSL1 is unsupported from 0.115 — [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic); [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security).

Feature flags and other keys
- Common `[features]` flags (default, maturity): `apps` true Stable; `goals` true Stable; `hooks` true Stable; `fast_mode` true Stable; `memories` false Stable; `multi_agent` true Stable; `remote_plugin` true Stable; `shell_snapshot` true Stable; `shell_tool` true Stable; `unified_exec` true Stable; `web_search`, `web_search_cached`, `web_search_request` Deprecated. Also settable with `codex --enable <name>` — [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic).
- `shell_environment_policy`: `inherit` (`all | core | none`), `set`, `filters` map of glob to `include|exclude`, `ignore_default_excludes` (default `true`); legacy `include_only` / `exclude` — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference); [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).
- `history.persistence` (`save-all | none`), `history.max_bytes`; transcripts at `~/.codex/history.jsonl` — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).
- `web_search`: `disabled | cached | indexed | live`, default `cached` — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- Compaction keys: `model_auto_compact_token_limit`, `model_auto_compact_token_limit_scope`, `model_post_turn_compact_threshold_percent`, `compact_prompt`, `experimental_compact_prompt_file` — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).

### Inferences
- A harness installed by Codex itself runs into the sandbox: `.codex/` and `.agents/` are read-only under the default `workspace-write`, so writing hooks, rules, skills or project config there needs an approval or a looser mode.
- In an empty folder with no `.git`, the default sandbox is `read-only`, so an install needs `git init` first or an explicit sandbox choice.
- Nothing in a project `.codex/` folder works until the user trusts the project. Trust is stored in the user's `~/.codex/config.toml`, which a repo cannot ship.
- A harness cannot ship `notify`, profiles or model-provider settings at project level; those are user-level only.
- The config reference still lists `profile` and `profiles` among ignored project keys while Advanced config says both were removed in 0.134.0+. Treat the old `[profiles.x]` form as dead.

### Gaps
- The full `requirements.toml` key table was not in the fetched portions. Keys seen by name only: `allowed_approvals_reviewers`, `auto_review`, `guardian_policy_config`, `apps`, `mcp_servers`, `plugins`, `rules`, `hooks`, `allow_managed_hooks_only`, `features.plugin_sharing`.
- The Windows equivalent of system config `/etc/codex/config.toml` was not stated (the page says "on Unix").
- `--full-auto` is not documented on the fetched approvals page; whether it still exists is `UNVERIFIED`.
- The dedicated Windows sandbox page was not fetched.

## 4. Codex hooks: existence, events, config format, input/output contract, exit codes, Windows

### Takeaway
Hooks exist, are on by default and listed as Stable, with 14 events configured in `hooks.json` or inline `[hooks]` TOML at system, user, trusted-project and plugin level. Non-managed hooks must be reviewed and trusted per hash before they run, and the docs call tool hooks a guardrail, not a complete enforcement boundary.

### Cited Findings
Status
- "Hooks are enabled by default." Disable with `[features]` `hooks = false`; `codex_hooks` is a deprecated alias. The feature table lists `hooks` as default true, Stable — [Hooks](https://learn.chatgpt.com/docs/hooks); [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic).

Locations
- System: `/etc/codex/hooks.json` (macOS/Linux) or `%ProgramData%\OpenAI\Codex\hooks.json` (Windows). User: `$CODEX_HOME/hooks.json` (default `~/.codex/hooks.json`; `%USERPROFILE%\.codex\hooks.json` on Windows). Trusted project: `.codex/hooks.json` — [Hooks](https://learn.chatgpt.com/docs/hooks).
- Each layer can instead declare hooks inline under `[hooks]` in its `config.toml`. Both formats in one layer load, with a startup warning. Matching hooks across sources are combined, so a duplicated command can run twice — [Hooks](https://learn.chatgpt.com/docs/hooks).

Events (14)
- `PreToolUse`, `PermissionRequest`, `PostToolUse`, `PreCompact`, `PostCompact`, `UserPromptSubmit`, `SubagentStop`, `Stop`, `PreModelRequest`, `PostModelRequest`, `Interrupt`, `SessionStart`, `SubagentStart`, `SessionEnd` — [Hooks](https://learn.chatgpt.com/docs/hooks).

Matchers
- `matcher` is a regex string; `"*"`, `""` or omission matches all. It filters: tool name for `PreToolUse`/`PostToolUse`/`PermissionRequest`; source for `SessionStart` (`startup`, `resume`, `clear`, `compact`, `fork`); trigger for `PreCompact`/`PostCompact` (`manual`, `auto`); reason for `SessionEnd` (currently only `other`); agent type for `SubagentStart`/`SubagentStop`. `UserPromptSubmit`, `Stop`, `Interrupt` and the model-request events ignore it. For `apply_patch`, the matcher can also use `Edit` or `Write` — [Hooks](https://learn.chatgpt.com/docs/hooks).

Format
- `hooks.json` example from the page:
  ```json
  {
    "hooks": {
      "SessionStart": [
        {
          "matcher": "startup|resume",
          "hooks": [
            {
              "type": "command",
              "command": "python3 ~/.codex/hooks/session_start.py",
              "statusMessage": "Loading session notes"
            }
          ]
        }
      ]
    }
  }
  ```
  — [Hooks](https://learn.chatgpt.com/docs/hooks)
- Inline TOML example:
  ```toml
  [[hooks.PreToolUse]]
  matcher = "^Bash$"

  [[hooks.PreToolUse.hooks]]
  type = "command"
  command = '/usr/bin/python3 "$(git rev-parse --show-toplevel)/.codex/hooks/pre_tool_use_policy.py"'
  timeout = 30
  statusMessage = "Checking Bash command"
  ```
  — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced)
- Handler types: only `command` and `mcp_tool` run; `prompt` and `agent` handlers are parsed but skipped. Handler keys include `async` (default `false`), `additionalContextLimit` (default `2500` tokens), `commandWindows` (alias `command_windows`), `timeout`, `statusMessage` — [Hooks](https://learn.chatgpt.com/docs/hooks); [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).

Input (JSON on stdin)
- Common fields: `session_id`, `transcript_path`, `cwd`, `hook_event_name`, `model`. Turn-scoped events add `turn_id`. `permission_mode` appears on `SessionStart`, `PreToolUse`, `PermissionRequest`, `PostToolUse`, `UserPromptSubmit`, `SubagentStart`, `SubagentStop`, `Stop`, `Interrupt` — [Hooks](https://learn.chatgpt.com/docs/hooks).
- Per event: `SessionStart`: `source`. `SessionEnd`: `reason`. `SubagentStart`: `agent_id`, `agent_type`. `SubagentStop`: `agent_id`, `agent_type`, `agent_transcript_path`, `stop_hook_active`, `last_assistant_message`. `PreToolUse`: `tool_name`, `tool_use_id`, `tool_input`. `PermissionRequest`: `tool_name`, `tool_input`. `PostToolUse`: `tool_name`, `tool_use_id`, `tool_input`, `tool_response`. `PostModelRequest`: `status`, `error`, `token_usage`. `PreCompact`/`PostCompact`: `trigger`. `UserPromptSubmit`: `prompt`. `Stop`: `stop_hook_active`, `last_assistant_message` — [Hooks](https://learn.chatgpt.com/docs/hooks).

Output
- Common JSON fields: `continue`, `stopReason`, `systemMessage`, `suppressOutput` (parsed but not implemented) — [Hooks](https://learn.chatgpt.com/docs/hooks).
- `hookSpecificOutput.additionalContext` adds developer context. `PreToolUse` uses `permissionDecision` (`deny` or `allow`), `permissionDecisionReason`, `updatedInput`. `PermissionRequest` uses `decision.behavior` (`allow` or `deny`, optional `message`). Legacy `decision: "block"` with `reason` is accepted for `PreToolUse`, `PostToolUse`, `UserPromptSubmit`, `SubagentStop`, `Stop` — [Hooks](https://learn.chatgpt.com/docs/hooks).

Exit codes and timeouts
- Exit `0`: success; plain stdout is added as context for some events and ignored for others; `SubagentStop` and `Stop` require JSON on stdout. Exit `2`: blocking, reason on stderr, for `PreToolUse`, `PostToolUse`, `UserPromptSubmit`, `SubagentStop`, `Stop` — [Hooks](https://learn.chatgpt.com/docs/hooks).
- Timeouts are in seconds, default 600; `SessionEnd` and `Interrupt` default to 1 with a maximum of 3 — [Hooks](https://learn.chatgpt.com/docs/hooks).

Trust, managed and plugin hooks
- Non-managed hooks must be reviewed and trusted before they run. Trust is tied to each hook's hash, so changed hooks are skipped until re-trusted. `/hooks` in the CLI reviews, trusts or disables. `--dangerously-bypass-hook-trust` skips persisted trust for one invocation — [Hooks](https://learn.chatgpt.com/docs/hooks).
- Managed hooks live under `[hooks]` in `requirements.toml`; `allow_managed_hooks_only = true` ignores user, project, session and plugin hooks; `managed_dir` / `windows_managed_dir` name where scripts are installed — [Hooks](https://learn.chatgpt.com/docs/hooks).
- Plugin hooks: the hooks page says `hooks/hooks.json` in the plugin root or a `hooks` entry in `.codex-plugin/plugin.json`, with env vars `PLUGIN_ROOT`, `PLUGIN_DATA`, and `CLAUDE_PLUGIN_ROOT`, `CLAUDE_PLUGIN_DATA` for compatibility — [Hooks](https://learn.chatgpt.com/docs/hooks); the plugin build page instead says root `plugin.json` with `extensions.com.openai.hooks`, treats `.codex-plugin/plugin.json` as a compatibility overlay, and says hooks apply only to manually installed Codex desktop plugins — [Build plugins](https://developers.openai.com/codex/plugins/build).

Limitations
- Hosted tools such as `WebSearch` do not trigger tool hooks. `PreToolUse` does not support `ask`, `continue: false`, `stopReason` or `suppressOutput`; using them fails the hook run and the tool call continues. `PermissionRequest` rejects `updatedInput`, `updatedPermissions`, `interrupt` — [Hooks](https://learn.chatgpt.com/docs/hooks).
- `async: true` hooks cannot block; up to eight run concurrently per session; `SessionEnd` always runs synchronously — [Hooks](https://learn.chatgpt.com/docs/hooks).
- Tool hooks are described as a guardrail, not a complete enforcement boundary — [Hooks](https://learn.chatgpt.com/docs/hooks).

Windows
- Windows paths are documented (`%ProgramData%\OpenAI\Codex\hooks.json`, `%USERPROFILE%\.codex\hooks.json`) and `commandWindows` gives a Windows-only command override — [Hooks](https://learn.chatgpt.com/docs/hooks).

Recent changes
- CLI 0.175.0 lets Agent Plugins declare hooks in `plugin.json`; CLI 0.177.0 keeps hook-controlled shell and patch arguments out of model metadata — [Codex changelog](https://learn.chatgpt.com/docs/changelog).

### Inferences
- A harness can ship `.codex/hooks.json` plus scripts, but they stay inert until the project is trusted and each hook is approved in `/hooks`. Any later edit to a hook changes its hash and needs re-approval, so harness updates must tell the user to re-trust.
- A `PreToolUse` hook can block with exit 2 or `permissionDecision: "deny"`, but one that returns unsupported fields fails the hook run and the tool call continues, so at least that case fails open (behaviour for other non-zero exit codes is a Gap below). Hard stops belong in sandbox settings, rules, or CI.
- Cross-platform harness hooks should set both `command` and `commandWindows`; the docs' examples use `python3` and POSIX shell syntax that will not run as-is on Windows.
- The event names, stdin fields and output fields closely mirror Claude Code's hook contract (plus `CLAUDE_PLUGIN_ROOT` compatibility), so one hook script can plausibly serve both tools. This is my inference from the names, not a documented guarantee.
- `Stop` with exit 2 or `decision: "block"` is the documented lever for a "do not finish until checks pass" loop; `stop_hook_active` exists to avoid infinite loops.

### Gaps
- The page does not define behaviour for exit codes other than 0 and 2 beyond reporting a hook failure.
- Which shell runs `command` on Windows is not stated in the fetched summary.
- Which events accept plain stdout as context was not enumerated in the summary.
- Which of the 14 events were added when is not dated on the fetched pages.
- "In cloud orchestration, only Global MCP hooks are supported" appeared in the summary without explanation.

## 5. Codex skills: SKILL.md format, discovery, frontmatter, invocation, progressive disclosure

### Takeaway
A skill is a folder with a `SKILL.md` (YAML frontmatter `name` and `description`, then instructions), discovered from `.agents/skills` in the repo, `$HOME/.agents/skills` for the user, `/etc/codex/skills` for admins, plus bundled system skills. Only names, descriptions and paths load up front; the body loads when the skill is chosen.

### Cited Findings
- Required frontmatter: `name` and `description`. The description drives implicit matching and should say when the skill should and should not trigger, with key use cases and trigger words first — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Folder contents: `SKILL.md` (required), `scripts/`, `references/`, `assets/`, `agents/openai.yaml` (all optional) — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Discovery locations: REPO `$CWD/.agents/skills`; REPO `$CWD/../.agents/skills` (parent folder, when inside a Git repo); REPO `$REPO_ROOT/.agents/skills`; USER `$HOME/.agents/skills`; ADMIN `/etc/codex/skills`; SYSTEM bundled with Codex (includes `skill-creator` and `skill-installer`) — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Codex scans from the working directory up to the repo root. Skills with the same `name` are not merged; both appear. Symlinked skill folders are followed — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Invocation: explicit via `/skills` or typing `$` in the CLI and IDE extension (`@` in ChatGPT); implicit when the task matches the `description` — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Progressive disclosure: the initial list holds name, description and file path for each skill and uses up to 2% of the context window, or 8,000 characters if the window is unknown. `skills.max_context_tokens` raises it up to 10,000 tokens. The full `SKILL.md` loads only when selected — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Config keys: `skills.config` (array; entries with `name` or `path` plus `enabled`; last match wins), `skills.bundled.enabled` (default `true`), `skills.include_instructions` (default `true`), `skills.max_context_tokens` — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- Disable example shape: a `[[skills.config]]` entry with an absolute `path` to a `SKILL.md` or a `name`, plus `enabled = false`. Bundled skills can be turned off per project with `enabled = false` under `[skills.bundled]` in a trusted `.codex/config.toml` — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- `agents/openai.yaml`: `interface` (`display_name`, `short_description`, `icon_small`, `icon_large`, `brand_color`, `default_prompt`); `policy.allow_implicit_invocation` (default `true`; `false` keeps explicit `$skill` only); `dependencies.tools` (`type`, `value`, `description`, `transport`, `url`) — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Install: `$skill-installer <name>` (e.g. `$skill-installer linear`); new skills are detected automatically, restart if not — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Skills are the authoring format; plugins are the distribution format — [Build skills](https://learn.chatgpt.com/docs/build-skills).
- Best-practice advice: one job per skill; start from 2 to 3 concrete use cases; add scripts only when they improve reliability; scaffold with `$skill-creator`; personal skills in `$HOME/.agents/skills`, team skills in `.agents/skills` in the repo — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- The harness article's team used "repository-embedded skills", including skills for DOM snapshots, screenshots and navigation — [Harness engineering](https://openai.com/index/harness-engineering/).

### Inferences
- Skills are the best-supported repo-shareable replacement for slash commands, since custom prompts are deprecated and user-only (see question 6).
- `.agents/skills` is vendor-neutral in name, and the frontmatter matches the wider Agent Skills format, so one skill folder can likely serve several agents. Cross-tool behaviour is `UNVERIFIED` here.
- The "parent folder" REPO location only applies inside a Git repo. In a multi-project parent that is not a repo, a shared skills folder in the parent is not discovered; use `$HOME/.agents/skills` or symlinks.
- `.agents/` is read-only under `workspace-write`, so Codex installing skills into a repo needs approval.

### Gaps
- `.codex/skills` did not appear as a discovery path on the fetched page; whether it still works as a legacy path is `UNVERIFIED`.
- Other optional frontmatter fields (for example `license`, `metadata`, `allowed-tools`) were not listed in the fetched summary.
- The Windows equivalent of `/etc/codex/skills` was not stated.
- Whether repo skills need the project to be trusted was not stated on the skills page.

## 6. Subagents / custom agents, custom prompts / slash commands, MCP, plugins, rules/execpolicy, notify, memories

### Takeaway
Custom agents are TOML files in `.codex/agents/` or `~/.codex/agents/`; rules are experimental Starlark `.rules` files in `rules/` under each config layer; plugins bundle skills, MCP servers and hooks and are listed in `.agents/plugins/marketplace.json`. Custom prompts are deprecated and user-only, `notify` is user-only, and memories are off by default and explicitly not a place for mandatory rules.

### Cited Findings
Subagents and custom agents
- Current releases enable subagent workflows by default (`features.multi_agent` true, `agents.enabled` default `true`). Subagent runs use more tokens — [Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents).
- Built-in agents: `default` (general fallback), `worker` (implementation and fixes), `explorer` (read-heavy exploration) — [Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents).
- Custom agent files: `~/.codex/agents/` (personal) and `.codex/agents/` (project). One standalone TOML file per agent; the `name` field, not the filename, is the source of truth. A custom agent named `explorer` overrides the built-in — [Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents).
- Required fields: `name`, `description`, `developer_instructions`. Optional: `model`, `model_reasoning_effort`, `model_reasoning_summary`, `model_verbosity`, capability-reducing feature keys (e.g. `features.shell_tool`, `features.apps`), skill controls (`skills.config`, `skills.bundled.enabled`, `skills.include_instructions`) — [Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents).
- Subagents inherit the parent turn's sandbox and approval settings. `sandbox_mode`, `approval_policy`, `model_provider` and `mcp_servers` in a custom agent file do not override the parent — [Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents).
- `[agents]` settings: `agents.max_concurrent_threads_per_session` (`agents.max_threads` is a legacy alias), `agents.default_subagent_model`, `agents.default_subagent_reasoning_effort`, `agents.interrupt_message`, `agents.<name>.config_file`, `agents.<name>.description` — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- Documented example sets: a PR review trio (`pr_explorer`, `reviewer`, `docs_researcher`) and frontend debugging (`code_mapper`, `browser_debugger`, `ui_fixer`) — [Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents).
- Recent: CLI 0.175.0 includes the host subagent roster in the initial context; CLI 0.174.0 adds an opt-in for async user messaging to spawned subagents — [Codex changelog](https://learn.chatgpt.com/docs/changelog).

Custom prompts / slash commands
- "Custom prompts are deprecated." Skills are the recommended replacement — [Custom prompts](https://learn.chatgpt.com/docs/custom-prompts).
- Files: top-level `.md` files in `~/.codex/prompts/` only. Frontmatter `description:` and `argument-hint:`. Placeholders `$1`–`$9`, `$ARGUMENTS`, named uppercase `$FILE` passed as `KEY=value`, `$$` for a literal `$`. Invoked as `/prompts:<name>`. Not shareable through a repository — [Custom prompts](https://learn.chatgpt.com/docs/custom-prompts).
- Built-in commands mentioned in official pages: `/init`, `/plan`, `/review`, `/goal`, `/skills`, `/hooks`, `/memories`, `/plugins`, `/experimental`, `/resume`, `/fork`, `/compact`, `/subagents`, `/theme`, `/apps`, `/status` — [Best practices](https://learn.chatgpt.com/guides/best-practices); [Hooks](https://learn.chatgpt.com/docs/hooks); [Long-running work](https://learn.chatgpt.com/docs/long-running-work); [Build skills](https://learn.chatgpt.com/docs/build-skills); [Memories](https://learn.chatgpt.com/docs/customization/memories?surface=app); [Codex changelog](https://learn.chatgpt.com/docs/changelog).

MCP
- Configured under `[mcp_servers.<id>]` in `config.toml`, or with `codex mcp add`. Supports STDIO and Streamable HTTP servers with OAuth — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- Keys: `command`, `args`, `cwd`, `env`, `env_vars`; `url`, `bearer_token_env_var`, `http_headers`, `env_http_headers`, `http_headers_helper`, `auth` (`oauth | chatgpt`); `enabled`, `required`, `startup_readiness` (`connection | catalog`), `startup_timeout_sec` (default 10s), `tool_timeout_sec` (default 60s), `enabled_tools`, `disabled_tools`, `default_tools_approval_mode` (`auto | prompt | writes | approve`), `tools.<tool>.approval_mode`, `supports_parallel_tool_calls`, `scopes`, `oauth_resource`, `oauth.client_id` — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference).
- `mcp_servers` is not in the list of keys ignored at project level — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).

Plugins
- Portable layout: root `plugin.json` (`$schema` `https://agent-plugins.org/schemas/1.0.0/plugin.schema.json`; `name`, `version`, `description`, `author`, `homepage`, `repository`, `license`, `keywords`; OpenAI settings under `extensions.com.openai`: `apps`, `hooks`, `onboardingSkill`, `interface`), `skills/<skill-name>/SKILL.md`, root `mcp.json` (`mcpServers`, each with a `type`), `.app.json`, `hooks/hooks.json`, `assets/` — [Build plugins](https://developers.openai.com/codex/plugins/build).
- `.codex-plugin/plugin.json` is an optional Codex compatibility overlay used only when `extensions.com.openai` is absent. The `@plugin-creator` scaffold produces this layout with optional `.mcp.json`, `.app.json`, `skills/`, `hooks/`, `scripts/`, `assets/` — [Build plugins](https://developers.openai.com/codex/plugins/build).
- Marketplaces: repo `$REPO_ROOT/.agents/plugins/marketplace.json` (plugins typically under `$REPO_ROOT/plugins/`); personal `~/.agents/plugins/marketplace.json` (plugins typically under `~/.codex/plugins/`); `$REPO_ROOT/.claude-plugin/marketplace.json` is also readable — [Build plugins](https://developers.openai.com/codex/plugins/build).
- Marketplace example from the page:
  ```json
  {
    "name": "local-repo",
    "interface": { "displayName": "Local Repo Plugins" },
    "plugins": [
      {
        "name": "my-plugin",
        "source": { "source": "local", "path": "./plugins/my-plugin" },
        "policy": { "installation": "AVAILABLE", "authentication": "ON_INSTALL" },
        "category": "Productivity"
      }
    ]
  }
  ```
  Source types also include `url`, `git-subdir` and `npm`. `policy.installation` values include `AVAILABLE`, `INSTALLED_BY_DEFAULT`, `NOT_AVAILABLE` — [Build plugins](https://developers.openai.com/codex/plugins/build).
- CLI: `codex plugin marketplace add` (GitHub `owner/repo[@ref]`, Git URL or local path; `--ref`, `--sparse PATH`), plus `list`, `upgrade [name]`, `remove <name>` — [Build plugins](https://developers.openai.com/codex/plugins/build).
- Install cache: `~/.codex/plugins/cache/$MARKETPLACE_NAME/$PLUGIN_NAME/$VERSION/` (`local` for local plugins). The cached copy is what loads — [Build plugins](https://developers.openai.com/codex/plugins/build).
- Project enablement in a trusted `.codex/config.toml`:
  ```toml
  [plugins."my-plugin@local-repo"]
  enabled = true
  ```
  Plugin-bundled hooks are skipped until reviewed and trusted — [Build plugins](https://developers.openai.com/codex/plugins/build).
- Recent: CLI 0.174.0 verifies signed plugin archives before install; CLI 0.177.0 adds `/plugins` search for installed ChatGPT plugins in Cloud — [Codex changelog](https://learn.chatgpt.com/docs/changelog).

Rules / execpolicy
- "Rules are experimental and may change." They control which commands Codex can run outside the sandbox — [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules).
- Locations: user `~/.codex/rules/` (TUI allow-list additions are written to `~/.codex/rules/default.rules`); project `<repo>/.codex/rules/`, loaded only when the project layer is trusted; Codex scans `rules/` under every active config layer at startup — [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules).
- Starlark `prefix_rule()` fields: `pattern` (required list; literal strings or union lists), `decision` (`allow` default, `prompt`, `forbidden`), `justification` (optional), `match` / `not_match` (inline examples validated at load). Most restrictive wins: `forbidden` > `prompt` > `allow` — [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules).
- Example from the page:
  ```python
  prefix_rule(
      pattern = ["gh", "pr", "view"],
      decision = "prompt",
      justification = "Viewing PRs is allowed with approval",
      match = [
          "gh pr view 7888",
          "gh pr view --repo openai/codex",
          "gh pr view 7888 --json title,body,comments",
      ],
      not_match = [
          "gh pr --repo openai/codex view 7888",
      ],
  )
  ```
  — [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules)
- Shell wrappers (`bash -lc`, `bash -c`, `zsh`/`sh` equivalents): a linear chain of plain words joined only by `&&`, `||`, `;` or `|` is split and each command evaluated; scripts with redirection, substitution, variables, wildcards or control flow are evaluated as one invocation — [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules).
- Test: `codex execpolicy check --pretty --rules ~/.codex/rules/default.rules -- gh pr view 7888 --json title,body,comments` — [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules).

notify and TUI notifications
- `notify = ["python3", "/path/to/notify.py"]`; the program receives one JSON argument with `type` (currently only `agent-turn-complete`), `thread-id`, `turn-id`, `cwd`, `input-messages`, `last-assistant-message`. `notify` is ignored in project config — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).
- `tui.notifications` (boolean or array of event types such as `agent-turn-complete`, `approval-requested`), `tui.notification_method` (`auto | osc9 | bel`), `tui.notification_condition` (`unfocused | always`) — [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).

Memories
- Off by default for local Codex (`[features]` `memories = true` or Settings > Personalization). Stored under the Codex home: `$CODEX_HOME/memories_v2/` in a fresh profile, `$CODEX_HOME/memories/` if it already exists. They are generated state; hand-editing is discouraged — [Memories](https://learn.chatgpt.com/docs/customization/memories?surface=app).
- Required team guidance belongs in `AGENTS.md` or checked-in docs; memories are a recall aid and should not be the only source of rules that must always apply — [Memories](https://learn.chatgpt.com/docs/customization/memories?surface=app).
- Keys: `memories.use_memories`, `memories.generate_memories`, `memories.version` (`v1 | v2`), `memories.disable_on_external_context`, `memories.max_rollout_age_days` (default 30), `memories.min_rollout_idle_hours` (default 6). `/memories` controls per-chat use — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference); [Memories](https://learn.chatgpt.com/docs/customization/memories?surface=app).

Goals and scheduled tasks
- `features.goals` (persisted goals and continuation) is on by default; `/goal` starts Goal mode — [Config reference](https://learn.chatgpt.com/docs/config-file/config-reference); [Long-running work](https://learn.chatgpt.com/docs/long-running-work).
- Scheduled tasks in the desktop app pick a project, prompt, cadence and a dedicated Git worktree or the local environment; prompts can invoke skills — [Best practices](https://learn.chatgpt.com/guides/best-practices).

### Inferences
- Project-level files a harness folder can ship for Codex: `AGENTS.md` (plus nested ones), `.codex/config.toml`, `.codex/hooks.json` and scripts, `.codex/rules/*.rules`, `.codex/agents/*.toml`, `.agents/skills/<name>/SKILL.md`, `.agents/plugins/marketplace.json` with `plugins/<name>/`, and ordinary `docs/`.
- User-level only (a harness can document but not ship in-repo): `~/.codex/config.toml` (trust, `notify`, profiles, providers), `~/.codex/AGENTS.md`, `~/.codex/prompts/`, memories, `$HOME/.agents/skills`, `~/.agents/plugins/marketplace.json`.
- The harness article's garbage-collection and doc-gardening agents map onto scheduled tasks plus skills, or onto custom agents in `.codex/agents/`. Scheduled tasks are a desktop-app feature, so they cannot be shipped as repo files as far as the fetched pages show.
- A custom agent cannot be given a tighter sandbox than its parent through its own file. "Read-only reviewer" agents must be limited by instructions or by feature keys such as `features.shell_tool`.
- Rules are experimental and only govern commands leaving the sandbox; they are not a general command filter.

### Gaps
- Not on the fetched pages, so `UNVERIFIED`: `agents.max_depth`, `agents.job_max_runtime_seconds`, `spawn_agents_on_csv`, `nickname_candidates`, and `sandbox_mode` as a working custom-agent field (the page says it does not override the parent).
- `host_executable` is not mentioned on the rules page.
- A dedicated MCP docs page was not fetched; whether project `.codex/config.toml` `mcp_servers` entries need extra approval is unconfirmed.
- The plugin build page was served from `developers.openai.com` without redirect, unlike the others; it may be a different vintage from the hooks page it conflicts with on manifest location.
- Whether scheduled tasks have any file-based definition was not covered.
- Codex cloud behaviour for agents, rules and plugins was not covered.

## 7. OpenAI guidance on ExecPlans / PLANS.md and on long-running tasks, verification and testing loops

### Takeaway
OpenAI's guidance converges on durable, checked-in markdown that fixes the target, the milestones with validation commands, and a living progress/decision log, with validation run after every milestone and failures fixed before moving on. Goal mode (`/goal`) makes the stated goal both the first prompt and the completion criterion.

### Cited Findings
ExecPlans cookbook
- An ExecPlan is a design document a coding agent can follow to deliver a working feature or system change; plans are "thorough design documents, and 'living documents'". "ExecPlan" is arbitrary shorthand the model was not trained on — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).
- The file is `.agent/PLANS.md`, referenced from AGENTS.md with a section titled "# ExecPlans" and the line: "When writing complex features or significant refactors, use an ExecPlan (as described in .agent/PLANS.md) from design to implementation." — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).
- The PLANS.md is "very similar to one that has enabled Codex to work for more than seven hours from a single prompt." — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).
- The recipe is marked archived ("is archived and may reference outdated models or APIs") and recommends `gpt-5.2-codex` — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).
- Non-negotiables: "Every ExecPlan must be fully self-contained."; it is a living document that stays self-contained at each revision; a novice with no repo knowledge must be able to implement it end to end; "Every ExecPlan must produce a demonstrably working behavior, not merely code changes to 'meet a definition'."; "Every ExecPlan must define every term of art in plain language or do not use it." — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).
- Required sections: Purpose / Big Picture; Progress; Surprises & Discoveries; Decision Log; Outcomes & Retrospective; Context and Orientation; Plan of Work; Concrete Steps; Validation and Acceptance; Idempotence and Recovery; Artifacts and Notes; Interfaces and Dependencies. Four living-document sections are marked non-optional; the fetch did not name them, and I presume they are Progress, Surprises & Discoveries, Decision Log, and Outcomes & Retrospective — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).
- Formatting: one fenced `md` block with no nested fences (omit the fence when the file holds only the plan); two newlines after headings; "Write in plain prose. Prefer sentences over lists."; checklists only in Progress, with timestamps — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).
- Living rules: log every design decision with reasoning; update Progress at every stopping point, splitting partial tasks into done and remaining; record surprises with short evidence such as test output; on revision, update all sections and add a note on what changed and why — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).
- "Milestones are narrative, not bureaucracy." Each milestone is independently verifiable. Validation needs runnable tests, expected outputs, end-to-end checks and acceptance phrased as behaviour a human can verify. Prototyping milestones are "acceptable—and often encouraged" — [Using PLANS.md](https://developers.openai.com/cookbook/articles/codex_exec_plans).

Long-horizon blog
- Four durable files: `Prompt.md` (`docs/prompt.md`: goals, non-goals, hard constraints, deliverables, "Done when"); `Plan.md` (`docs/plans.md`: milestones "small enough to complete in one loop", acceptance criteria with validation commands, stop-and-fix rule, decision notes, intended architecture); `Implement.md` (`docs/implement.md`: runbook making the plan the source of truth, validation after each milestone, scoped diffs, continuous doc updates); `Documentation.md` (`docs/documentation.md`: milestone status, decisions, run and demo commands, known issues) — [Run long horizon tasks with Codex](https://developers.openai.com/blog/run-long-horizon-tasks-with-codex).
- Prompt.md freezes "the target so the agent doesn't 'build something impressive but wrong.'" — [Run long horizon tasks with Codex](https://developers.openai.com/blog/run-long-horizon-tasks-with-codex).
- Loop: plan, edit, run tools (tests, build, lint), observe, repair, update docs and status, repeat. Example run: about 25 hours uninterrupted, about 13M tokens, about 30k lines, GPT-5.3-Codex at "Extra High" — [Run long horizon tasks with Codex](https://developers.openai.com/blog/run-long-horizon-tasks-with-codex).

Goal mode and long-running work docs
- `/goal` works in the desktop app, CLI and IDE extension. "The goal text becomes both the first prompt and the completion criteria for the task." The goal can be paused, resumed, edited or cleared — [Long-running work](https://learn.chatgpt.com/docs/long-running-work).
- Define done with outcome, constraints and verification. Example: "Preserve existing behavior, compile in strict mode without explicit `any` types, and make the full test suite pass." — [Long-running work](https://learn.chatgpt.com/docs/long-running-work).
- If the outcome is unclear, start with `/plan`, have Codex interview you, then start the result with `/goal` — [Long-running work](https://learn.chatgpt.com/docs/long-running-work).
- "Starting a goal doesn’t grant ChatGPT broader access."; it keeps the same sandbox and approval policy and "pauses when it needs a decision" — [Long-running work](https://learn.chatgpt.com/docs/long-running-work).
- Parallel work: each chat keeps its own context and goal; avoid two chats changing the same files; use worktrees for separate checkouts — [Long-running work](https://learn.chatgpt.com/docs/long-running-work).

Verification in the best-practices page and the harness article
- Ask Codex to write or update tests, run relevant checks (tests, lint, format, type checks), confirm behaviour and review the diff. `/review` reviews against a base branch, uncommitted changes, a commit or custom instructions. Teams can keep a `code_review.md` referenced from `AGENTS.md`. The page says OpenAI has Codex review 100% of its PRs — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- The harness article keeps `docs/PLANS.md` plus `docs/exec-plans/active/`, `docs/exec-plans/completed/` and `docs/exec-plans/tech-debt-tracker.md` — [Harness engineering](https://openai.com/index/harness-engineering/).

### Inferences
- Three official plan locations exist: `.agent/PLANS.md` (archived cookbook), `docs/PLANS.md` with `docs/exec-plans/{active,completed}/` (harness article, newest and most structured), and `docs/plans.md` (long-horizon blog). The harness article's layout is the natural default; note `.agent/` (singular) is not one of Codex's protected or discovered folders.
- A harness can split the cookbook's content in two: a `PLANS.md` that states the rules and skeleton, and one plan file per piece of work that moves from `active/` to `completed/`.
- A `Stop` hook that blocks until validation commands pass is a possible mechanical form of the stop-and-fix rule. OpenAI's pages do not themselves recommend this; it is my combination of questions 4 and 7.
- The common thread is evidence-based completion: every source ties "done" to commands or observable behaviour.

### Gaps
- The full ExecPlan skeleton template text was not returned verbatim by the fetch; only section names and rules are recorded.
- The cookbook page gave no author or date in the fetched content; the long-horizon blog gave neither explicitly.
- `UNVERIFIED` (search-result summary only, page not fetched): a goals cookbook at `https://developers.openai.com/cookbook/examples/codex/using_goals_in_codex` reportedly lists six goal parts (outcome, verification surface, constraints, boundaries, iteration policy, blocked stop condition), a template "/goal <desired end state> verified by <specific evidence> while preserving <constraints>", and availability from Codex 0.128.0.
- `UNVERIFIED` and unfetched: an OpenAI white paper on long-running work at `https://cdn.openai.com/pdf/8a9f00cf-d379-4e20-b06f-dd7ba5196a11/OAI_WhitePaper_Codex-maxxing26.pdf`, and the use-case pages `https://developers.openai.com/codex/use-cases/follow-goals/` and `https://developers.openai.com/codex/use-cases/iterate-on-difficult-problems`.

## 8. Official OpenAI best-practice pages for Codex (best practices, prompting, AGENTS.md guide) and current state of the docs

### Takeaway
The official best-practices page tells users to keep AGENTS.md short and practical, add rules only after repeated mistakes, move task-specific guidance into separate files, and turn repeated prompts into skills. As of 2026-12-11 the Codex docs live on learn.chatgpt.com and the CLI is at 0.177.1.

### Cited Findings
State of the docs
- `developers.openai.com/codex/*` pages redirect (308) to `learn.chatgpt.com`; for example the AGENTS.md guide is at [learn.chatgpt.com/docs/agent-configuration/agents-md](https://learn.chatgpt.com/docs/agent-configuration/agents-md) and best practices at [learn.chatgpt.com/guides/best-practices](https://learn.chatgpt.com/guides/best-practices).
- Latest entries on 2026-12-11: Codex CLI 0.177.1, 0.177.0 and 0.176.1 (2026-12-11); Codex app 26.1209 (2026-12-10); CLI 0.175.0 (2026-12-09); CLI 0.174.0 (2026-12-04) — [Codex changelog](https://learn.chatgpt.com/docs/changelog).

Prompting and planning
- Prompts should carry Goal, Context, Constraints and Done when ("What should be true before the task is complete, such as tests passing."). Use `@` mentions for files — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- Plan first for complex or ambiguous work; Plan mode via `/plan` or Shift+Tab "lets Codex gather context, ask clarifying questions, and build a stronger plan before implementation." For long multi-step work use a `PLANS.md` or execution-plan template — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- The page names current models as GPT-6.2 Sol and GPT-6.2 Astra with reasoning-effort guidance; the profile example elsewhere uses `model = "gpt-6.1-sol"` — [Best practices](https://learn.chatgpt.com/guides/best-practices); [Advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced).

AGENTS.md advice
- "Think of AGENTS.md as an open-format README for agents." Cover repo layout, how to run the project, build/test/lint commands, conventions and PR expectations, do-not rules, and how to verify work — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- `/init` scaffolds a starter file. Layering: global in `~/.codex`, repo-level, and subdirectory files; "If there's a more specific file closer to your current directory, that guidance wins." — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- Keep it short and accurate; add rules only after repeated mistakes; move task-specific guidance (planning, code review, architecture) into separate markdown files; when Codex repeats a mistake, ask for a retrospective and update `AGENTS.md` — [Best practices](https://learn.chatgpt.com/guides/best-practices).

Configuration, tools and sessions
- Personal defaults in `~/.codex/config.toml`, repo-specific behaviour in `.codex/config.toml`, CLI overrides for one-offs. Start with default permissions and loosen only for trusted repos or specific workflows — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- Use MCP when context lives outside the repo or changes often; start with one or two tools — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- Skills: if you keep reusing a prompt or correcting a workflow, make it a skill. Skills define the method; scheduled tasks define the timing; make a workflow reliable by hand before scheduling it — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- One chat per coherent unit of work; offload bounded work (exploration, tests, triage) to subagents — [Best practices](https://learn.chatgpt.com/guides/best-practices).
- Listed common mistakes: durable rules kept in prompts instead of `AGENTS.md` or a skill; not telling the agent how to run builds and tests; skipping planning; granting full permissions too early; running live tasks on the same files without Git worktrees; scheduling tasks before they work by hand; watching step by step; one chat for a whole project — [Best practices](https://learn.chatgpt.com/guides/best-practices).

### Inferences
- The best-practices page and the harness article agree: short root AGENTS.md, detail pushed into linked files, rules added in response to observed failures.
- The docs move to learn.chatgpt.com and the ChatGPT/Codex product merging visible in page wording ("ChatGPT desktop app", "ChatGPT Work") mean older `developers.openai.com/codex/...` links in existing guides still resolve but page paths have changed. A harness should link to the new paths or avoid deep links.
- With CLI releases arriving several per week, key names in this note (especially hooks, rules marked experimental, plugins, profiles) should be re-checked at build time.

### Gaps
- The dedicated prompting guide (`/codex/prompting`, including its `#goal-mode` section) was not fetched.
- The changelog page was truncated at the first 100,000 characters, so I could not date when hooks became default-on, when `approval_policy = "untrusted"` was retired, or when the docs moved domains.
- The github.com/openai/codex repository docs and releases were not fetched, so nothing here is cross-checked against the source repo.
- Codex cloud-specific setup (environments, setup scripts) was not researched.
