# GitHub prior art: open-source harness and spec-driven-development kits for AI coding agents (as of 2026-12-11)

Method note (applies to every section). Repository metadata (stars, licence, last push, latest release, head commit) was read from the GitHub REST API on 2026-12-11 with `gh api repos/<owner>/<repo>`, `.../releases/latest` and `.../commits?per_page=1`. File layouts come from `git/trees/HEAD?recursive=1` (none truncated) and file contents from the default branch at the head commit listed in the table in section 1. Links point at the default branch; the head commit and date in the table pin what was read. Five web pages (the OpenAI blog post, the OpenAI cookbook article, the martinfowler.com article, and two kiro.dev docs pages) were read through a summarising fetch tool, so text attributed to them is the tool's extraction, not a byte-for-byte copy. Per-project notes for GSD Core come from the `next` branch, whose docs use version numbers ("What's new in 1.7.0", "v1.42.1") that do not line up with the latest release tag v1.24.0; treat that content as current-branch, not as a specific release. Anything marked `UNVERIFIED` was not confirmed on a fetched page.

## 1. Which projects are the most relevant and credible?

### Takeaway
Six projects are both heavily used and actively maintained, and each contributes a distinct reusable idea: Spec Kit (manifest-tracked install and upgrade, per-agent integrations), OpenSpec (brownfield delta specs and archive), Superpowers (agent-neutral skills plus a thin per-harness bootstrap), GSD Core (a `.planning/` state tree with a machine-readable `STATE.md`), beads (a dependency-graph task store), and AWS AI-DLC (one neutral core with per-harness adapters, state file plus audit trail). Several names in the brief have moved or changed: GSD's original repo is archived and continues as `open-gsd/gsd-core`, beads now lives at `gastownhall/beads` and stores data in Dolt, and Conductor's README now documents Antigravity and Claude Code only.

### Cited Findings

#### Metadata table (GitHub API, 2026-12-11)

| Project (resolved `full_name`) | Stars | Licence (API `spdx_id`) | Latest release (date) | Head commit (date), default branch | Archived |
|---|---|---|---|---|---|
| [github/spec-kit](https://github.com/github/spec-kit) | 155,135 | MIT | v1.5.0 (2026-12-09) | e22affd21e (2026-12-11), `main` | no |
| [Fission-AI/OpenSpec](https://github.com/Fission-AI/OpenSpec) | 76,923 | MIT | v2.3.0 (2026-12-02) | e6dd0c847f (2026-12-11), `main` | no |
| [bmad-code-org/BMAD-METHOD](https://github.com/bmad-code-org/BMAD-METHOD) | 56,536 | NOASSERTION (MIT text plus trademark notice) | v7.2.1 (2026-12-07) | 5b9138e610 (2026-12-07), `main` | no |
| [obra/superpowers](https://github.com/obra/superpowers) | 336,370 | MIT | v7.0.2 (2026-11-03) | 22f0b463e7 (2026-11-03), `main` | no |
| [gsd-build/get-shit-done](https://github.com/gsd-build/get-shit-done) | 64,053 | MIT | v1.42.3 (2026-05-16) | bdcaab2c75 (2026-05-31), `main` | **yes** |
| [open-gsd/gsd-core](https://github.com/open-gsd/gsd-core) (GSD successor) | 12,207 | MIT | v1.24.0 (2026-11-29) | 785438a438 (2026-12-11), `next` | no |
| [gastownhall/beads](https://github.com/gastownhall/beads) (redirect from `steveyegge/beads`) | 29,576 | MIT | v1.4.0 (2026-12-10) | fe6d3ca86e (2026-12-10), `main` | no |
| [eyaltoledano/claude-task-master](https://github.com/eyaltoledano/claude-task-master) | 28,616 | NOASSERTION (MIT with Commons Clause) | task-master-ai@0.43.1 (2026-03-31) | c0c98d367c (2026-04-23), `main` | no |
| [anthropics/claude-quickstarts](https://github.com/anthropics/claude-quickstarts) (`autonomous-coding/`) | 22,393 | MIT | no releases | e8af19b80b (2026-12-09), `main` | no |
| [gemini-cli-extensions/conductor](https://github.com/gemini-cli-extensions/conductor) | 3,873 | Apache-2.0 | conductor-v0.4.1 (2026-03-11) | 6e8f9a860b (2026-09-01), `main` | no |
| [buildermethods/agent-os](https://github.com/buildermethods/agent-os) | 5,685 | MIT | v3.0.0 (2026-01-20) | e892e61d32 (2026-10-07), `main` | no |
| [awslabs/aidlc-workflows](https://github.com/awslabs/aidlc-workflows) | 6,517 | MIT-0 | v2.12.0 (2026-12-09) | e3d35f9330 (2026-12-11), `main` | no |
| [humanlayer/12-factor-agents](https://github.com/humanlayer/12-factor-agents) | 27,672 | NOASSERTION | no releases | d20c728368 (2025-09-21), `main` | no |
| [humanlayer/advanced-context-engineering-for-coding-agents](https://github.com/humanlayer/advanced-context-engineering-for-coding-agents) | 2,869 | none declared | no releases | da16ab7362 (2026-10-16), `main` | no |
| [humanlayer/humanlayer](https://github.com/humanlayer/humanlayer) | 13,031 | Apache-2.0 | pro-0.20.0 (2025-12-23) | 08f6748f39 (2026-12-06), `main` | no |
| [intellectronica/ruler](https://github.com/intellectronica/ruler) | 3,018 | MIT | v0.3.46 (2026-10-22) | 1897a4c008 (2026-12-09), `main` | no |
| [dyoshikawa/rulesync](https://github.com/dyoshikawa/rulesync) | 1,716 | MIT | v46.0.0 (2026-12-10) | 0eed9787e0 (2026-12-11), `main` | no |
| [Chachamaru127/claude-code-harness](https://github.com/Chachamaru127/claude-code-harness) | 3,244 | MIT | v5.16.0 (2026-10-15) | aeb665e8cc (2026-11-11), `main` | no |
| [revfactory/codex-harness](https://github.com/revfactory/codex-harness) | 74 | Apache-2.0 | no releases | 80f8217b5b (2026-09-24), `main` | no |
| [lopopolo/harness-engineering](https://github.com/lopopolo/harness-engineering) | 2,783 | CC-BY-4.0 | v1.0.0 (2026-07-18) | 226c8d35fb (2026-07-18), `trunk` | no |
| [kirodotdev/Kiro](https://github.com/kirodotdev/Kiro) | 4,534 | none declared | no releases | efac9e3a1e (2026-11-05), `main` | no |
| [agentsmd/agents.md](https://github.com/agentsmd/agents.md) | 25,961 | MIT | no releases | d001185d79 (2026-09-10), `main` | no |
| [openai/codex](https://github.com/openai/codex) | 137,967 | Apache-2.0 | rust-v0.177.1 (2026-12-11) | 21755a23f6 (2026-12-11), `main` | no |

#### Moves, renames and status changes
- The original GSD repository is archived; its README is now a redirect stating "This repository is no longer the active home for GSD development. The project now continues as **GSD Core** in the Open GSD repository" — [gsd-build/get-shit-done README](https://github.com/gsd-build/get-shit-done/blob/main/README.md). `gsd-build/gsd-2` (7,716 stars) is also archived (last push 2026-05-22) — [gsd-build/gsd-2](https://github.com/gsd-build/gsd-2).
- `steveyegge/beads` resolves through the API to `gastownhall/beads`, and the README describes it as a "Distributed graph issue tracker for AI agents, powered by Dolt" — [beads README](https://github.com/gastownhall/beads/blob/main/README.md). The brief's "JSONL + git" description is out of date: "`.beads/issues.jsonl` is an export", and Dolt is "the default (and only) storage backend" — [beads README](https://github.com/gastownhall/beads/blob/main/README.md), [beads quickstart](https://github.com/gastownhall/beads/blob/main/docs/getting-started/quickstart.md).
- Conductor's repository description is "A plugin for AI coding agents (Antigravity, Claude Code)" and its README install guide has two sections, Antigravity and Claude Code — [conductor README](https://github.com/gemini-cli-extensions/conductor/blob/main/README.md).
- Spec Kit has broadened beyond SDD: its tagline is "Build with a spec, fix a bug, or assess an idea", and the `--ai` flag in the brief is now `--integration <key>` — [spec-kit README](https://github.com/github/spec-kit/blob/main/README.md), [core commands](https://github.com/github/spec-kit/blob/main/docs/overview/core.md).
- OpenSpec 2.x renamed its commands: "Coming from 1.x and its `/opsx:*` commands? See Upgrade to 2.0", and skills are invoked as `/openspec-propose` or, on Codex, `$openspec-propose` — [OpenSpec README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md).
- BMAD is at v7 with a different shape from v6: a single `bmad` front-door agent, skills-format modules, and legacy v6.12 kept on a frozen branch (`npx bmad-method@6 install`) — [BMAD README](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/README.md).

#### Repositories explicitly named "harness" (GitHub search by stars, 2026-12-11)
- `claude code harness`: [Chachamaru127/claude-code-harness](https://github.com/Chachamaru127/claude-code-harness) (3,244 stars, MIT) is the largest installable kit; it covers Claude Code, Codex CLI, Cursor and Grok and keeps "the specification in `spec.md` and tasks in `Plans.md`" — [README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md).
- `codex harness`: [revfactory/codex-harness](https://github.com/revfactory/codex-harness) (74 stars, Apache-2.0) is "A project-scoped harness factory for Codex" that "inspects a project, designs a small team, and creates native Codex agents and reusable skills" — [README](https://github.com/revfactory/codex-harness/blob/main/README.md). Other hits were small: [ganimjeong/Harness-for-codex](https://github.com/ganimjeong/Harness-for-codex) (51 stars), [agentcrew-academy/claude-codex-harness-sync](https://github.com/agentcrew-academy/claude-codex-harness-sync) (54 stars).
- `harness engineering`: mostly learning material and lists, not installable kits: [walkinglabs/learn-harness-engineering](https://github.com/walkinglabs/learn-harness-engineering) (27,112 stars, MIT), [ai-boost/awesome-harness-engineering](https://github.com/ai-boost/awesome-harness-engineering) (5,347), [walkinglabs/awesome-harness-engineering](https://github.com/walkinglabs/awesome-harness-engineering) (4,881, CC0-1.0), [lopopolo/harness-engineering](https://github.com/lopopolo/harness-engineering) (2,783, CC-BY-4.0), [QoderAI/better-harness](https://github.com/QoderAI/better-harness) (2,499, MIT).
- `agent harness`: top hits are agent runtimes or large skill collections rather than repo-install kits: [affaan-m/ECC](https://github.com/affaan-m/ECC) (321,258 stars, MIT, v2.2.3 2026-10-01), [ruvnet/ruflo](https://github.com/ruvnet/ruflo) (84,110), [langchain-ai/deepagents](https://github.com/langchain-ai/deepagents) (31,956). Contents of these were not examined.
- `AGENTS.md template`: no hit above 70 stars; the closest in spirit is [jamesondh/dotplan](https://github.com/jamesondh/dotplan) (9 stars, "A tiny AGENTS.md template: the map, the rules, the checks, and commits that say why").
- `spec-driven development`: also surfaced [Pimzino/spec-workflow-mcp](https://github.com/Pimzino/spec-workflow-mcp) (4,304, GPL-3.0), [spec-kitty/spec-kitty](https://github.com/spec-kitty/spec-kitty) (1,772, MIT, v3.2.7) and [k1ein-chen/Harness-Starter](https://github.com/k1ein-chen/Harness-Starter) (118, MIT, a Claude Code template that integrates OpenSpec). Not examined beyond metadata.

#### OpenAI's own harness-engineering layout
- OpenAI's post "Harness engineering: leveraging Codex in an agent-first world" (Ryan Lopopolo, 2026-02-11) shows this repository layout — [OpenAI](https://openai.com/index/harness-engineering/):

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

- The same post says a short AGENTS.md (roughly 100 lines) is injected into context and acts as a map ("the table of contents"), with `docs/` as the system of record — [OpenAI](https://openai.com/index/harness-engineering/).
- OpenAI's cookbook article "Using PLANS.md for multi-hour problem solving" places the plan spec at `.agent/PLANS.md` and enables it with this AGENTS.md snippet: "When writing complex features or significant refactors, use an ExecPlan (as described in .agent/PLANS.md) from design to implementation." The page is marked archived — [OpenAI cookbook](https://developers.openai.com/cookbook/articles/codex_exec_plans.md). The cookbook path (`.agent/PLANS.md`) differs from the blog layout (`docs/PLANS.md`).
- [lopopolo/harness-engineering](https://github.com/lopopolo/harness-engineering) is the same author's personal "anthology, field guide, and agent context bundle" (CC-BY-4.0). It ships `AGENTS.md`, `ARCHITECTURE.md`, `CLAUDE.md`, `docs/` (thirteen topic folders such as `authority`, `proof`, `just-in-time-context`, `tool-legibility`), `playbooks/improve-harness.md`, `playbooks/repository-review.md`, `evals/` and `sources/` — [repo tree](https://github.com/lopopolo/harness-engineering/tree/trunk).

#### Secondary comparison
- (Secondary source.) Birgitta Böckeler's article on martinfowler.com comparing Kiro, Spec Kit and Tessl (2025-10-15; exact title `UNVERIFIED`) defines three levels: spec-first, spec-anchored and spec-as-source, and judges that all reviewed tools are spec-first but not all aim further — [martinfowler.com](https://martinfowler.com/articles/exploring-gen-ai/sdd-3-tools.html). It predates Spec Kit 1.x and OpenSpec 2.x, so its file-layout details are historical.

### Inferences
- For a Codex-first generic harness, the closest structural precedents are AI-DLC (neutral core plus per-harness runtime, explicit Codex guide), Spec Kit's Codex integration (skills under `.agents/skills/`, events in `.codex/config.toml`) and revfactory/codex-harness (native `.codex/agents/*.toml`). Superpowers is the strongest precedent for agent-neutral skill wording.
- Star counts are a weak credibility signal here; activity (release within the last two weeks for Spec Kit, OpenSpec, BMAD, beads, AI-DLC, rulesync) and documented upgrade/uninstall paths are better discriminators. Task Master (last release 2026-03-31) and Conductor (last release 2026-03-11) look comparatively slow-moving.
- Most "harness"-named repositories are either runtimes or curricula. Installable project-level kits are still mostly branded as SDD or workflow frameworks.

### Gaps
- A GitHub repository search scoped to the `openai` org for "harness", "agents.md", "skills", "exec-plans" and "plugins" returned no repository that demonstrates the blog's `docs/exec-plans` layout. Adjacent hits, recorded from search metadata only: [openai/skills](https://github.com/openai/skills) ("Skills Catalog for Codex", 29,449 stars, pushed 2026-10-28), [openai/plugins](https://github.com/openai/plugins) (8,650 stars), [openai/role-specific-plugins](https://github.com/openai/role-specific-plugins) ("Role-specific Codex plugin templates", 563 stars) and [openai/openai-codemod](https://github.com/openai/openai-codemod) ("A Codex plugin for planning, executing, and independently verifying code migrations", 81 stars). Their contents were not examined. Code search inside the org was not run, so an example could exist under a different name.
- For `humanlayer/12-factor-agents` only the README's factor list and licence lines were read (last push 2025-09-21); the individual factor pages were not.
- `affaan-m/ECC`, `ruvnet/ruflo`, `spec-kitty`, `spec-workflow-mcp`, `Harness-Starter` and `agentsmd/agents.md` were recorded from metadata only.
- GitHub's own blog post on Spec Kit and any Thoughtworks Technology Radar entry were not fetched.
- Star counts are as returned by the API on 2026-12-11 and were not cross-checked against any other source.

## 2. Per project: installed tree, installer, behaviour on a non-empty repo, upgrade and uninstall, multi-agent mechanism

### Takeaway
The mature kits have converged on three install properties: a project-local data folder that is never overwritten, generated per-agent files tracked by a hash or version manifest so upgrades and uninstalls can tell managed files from user edits, and marker-delimited blocks when a shared file such as `AGENTS.md` must be touched. Delivery has shifted from per-agent command files to the Agent Skills format (`<agent-dir>/skills/<name>/SKILL.md`), with Codex invoked through a `$` prefix. The sources disagree on where Codex skills go: Spec Kit, OpenSpec, AI-DLC, Ruler and codex-harness write project skills to `.agents/skills/`, and OpenSpec calls `.codex/skills` a legacy path, yet GSD Core's global install writes `~/.codex/skills/`. This must be settled against Codex's own documentation before the harness picks a path.

### Cited Findings

#### Spec Kit (github/spec-kit, v1.5.0)
- Install: `uv tool install specify-cli`, then `specify init my-project --integration copilot`; needs Python 3.11+ and uv; PowerShell scripts "require PowerShell 7+" — [README](https://github.com/github/spec-kit/blob/main/README.md). One-shot form: `uvx --from git+https://github.com/github/spec-kit.git@vX.Y.Z specify init --here --integration copilot` — [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md).
- `init` options: `--integration <key>`, `--script sh|ps|py`, `--here`, `--force` ("Force merge/overwrite when initializing in an existing directory"), `--preset <id>`, `--ignore-agent-tools`, `--allow-symlinks`. Non-interactive runs default to GitHub Copilot unless `SPECKIT_INTEGRATION_DEFAULT` is set — [core commands](https://github.com/github/spec-kit/blob/main/docs/overview/core.md).
- Installed paths named in the docs: `.specify/memory/constitution.md`, `.specify/templates/`, `.specify/scripts/{bash,powershell,python}/`, `.specify/init-options.json`, `.specify/integration.json` (lists `installed_integrations`), `.specify/feature.json` (current-feature pointer), a managed `.specify/.gitignore` (excludes `feature.json` and `extensions/*/local-config.yml`), and per-feature folders under `specs/NNN-name/` — [core commands](https://github.com/github/spec-kit/blob/main/docs/overview/core.md), [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md). Extensions add `.specify/bugs/<slug>/` and `.specify/assessments/<slug>/` — [README](https://github.com/github/spec-kit/blob/main/README.md).
- Source templates in the repo: `templates/{checklist,constitution,plan,tasks,...}-template.md`, and three parallel script sets (`scripts/bash/*.sh`, `scripts/powershell/*.ps1`, `scripts/python/*.py`: `check-prerequisites`, `common`, `create-new-feature`, `resolve-template`, `setup-plan`, `setup-tasks`) — [repo tree](https://github.com/github/spec-kit/tree/main/scripts).
- Existing project: "Before initialization, commit or stash existing work and create a branch for the adoption", then `specify init --here --force --integration <key>`. "`--force` allows initialization in a non-empty directory and may replace files at conflicting managed paths... It does not delete the rest of your application." Init "does not rewrite your application or infer specifications for existing behavior." — [existing projects](https://github.com/github/spec-kit/blob/main/docs/how-to/existing-projects.md).
- Upgrade: CLI via `specify self upgrade` (with `--dry-run`, `--tag`); project files via `specify integration upgrade <key>` then `specify extension update`. "The integration upgrade command uses the install manifest to detect local edits. If a managed integration file was modified after install, the command stops and asks you to inspect the change or rerun with `--force`." Shared scripts and templates are refreshed only "when they are unchanged from the previous managed copy". `specs/` and the constitution are never touched — [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md).
- Windows caveat: "On Windows, `uv` cannot replace the tool environment `specify` is running from", so `specify self upgrade` prints the command to run after exit — [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md).
- Uninstall: `specify integration uninstall [<key>]`; "Manifest-tracked generated files use content hashes for cleanup": unmodified files are removed, modified ones kept unless `--force`. `specify integration switch <key>` and `use` change the default integration — [integration CLI](https://github.com/github/spec-kit/blob/main/docs/integrations/cli.md).
- Multi-agent mechanism: generated per-integration files, more than 40 integration keys documented (including `claude`, `codex`, `gemini`, `copilot`, `generic`, `none`) — [integrations docs folder](https://github.com/github/spec-kit/tree/main/docs/integrations). For Codex: "Skills are installed as `.agents/skills/speckit-<command>/SKILL.md`. Invoke them in Codex's chat with a dollar prefix, for example `$speckit-specify`"; "Native events use `.codex/config.toml`"; "Codex dev-mode registration writes skill files rather than symlinking them" — [Codex integration](https://github.com/github/spec-kit/blob/main/docs/integrations/codex.md).
- Multi-project parent: "A Spec Kit project is **directory-scoped**: the project is whichever directory contains `.specify/`. A monorepo can hold several independent Spec Kit projects under one repository root." Root resolution "prefers the **nearest** `.specify/` over the Git toplevel"; `SPECIFY_INIT_DIR` targets a member project from outside it — [monorepo guide](https://github.com/github/spec-kit/blob/main/docs/how-to/monorepo.md).
- Plan template sections: Summary, Technical Context, Constitution Check ("*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*" with the body "[Gates determined based on constitution file]"), Project Structure (three source-layout options marked "[REMOVE IF UNUSED]"), and Complexity Tracking ("Fill ONLY if Constitution Check has violations that must be justified") — [plan template](https://github.com/github/spec-kit/blob/main/templates/plan-template.md).
- Layering: extensions, presets (including a bundled `lean` preset), workflows and bundles, with a "project-local override" for one-off template changes — [README](https://github.com/github/spec-kit/blob/main/README.md).

#### OpenSpec (Fission-AI/OpenSpec, v2.3.0)
- Install: standalone binary via `curl -fsSL https://openspec.dev/cli/install.sh | sh` or PowerShell `irm https://openspec.dev/cli/install.ps1 | iex`; or `npm install -g @fission-ai/openspec@latest` (Node.js 22.20.0+), Homebrew, pnpm, yarn, bun, Nix. Then `openspec init` in the project — [README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md).
- AI-run install: the docs give a prompt to paste into a coding assistant that "installs the CLI, initializes this project, and reports back what actually happened"; it "asks before anything privileged and never edits your shell startup files" — [installation](https://github.com/Fission-AI/OpenSpec/blob/main/docs/installation.md).
- What `init` creates — [CLI reference](https://github.com/Fission-AI/OpenSpec/blob/main/docs/cli.md):

```
openspec/
├── specs/              # Your specifications (source of truth)
├── changes/            # Proposed changes
└── config.yaml         # Project configuration

.claude/skills/         # Claude Code skills (if claude selected)
.cursor/skills/         # Cursor skills (if cursor selected)
.cursor/commands/       # Cursor OPSX commands (if delivery includes commands)
.agents/skills/         # Shared skills for AGENTS.md-compatible tools (if agents selected)
```

- Per-change layout — [getting started](https://github.com/Fission-AI/OpenSpec/blob/main/docs/getting-started.md):

```
openspec/
├── specs/              # Source of truth (your system's behavior)
│   └── <domain>/
│       └── spec.md
├── changes/            # Proposed updates (one folder per change)
│   └── <change-name>/
│       ├── proposal.md
│       ├── design.md
│       ├── tasks.md
│       └── specs/      # Delta specs (what's changing)
│           └── <domain>/
│               └── spec.md
└── config.yaml         # Project configuration (optional)
```

- `init` flags: `--tools <list>` (`all`, `none`, or comma-separated IDs), `--force` ("Auto-cleanup legacy files without prompting"), `--profile core|custom`. Defaults: "profile `core`, delivery `both`, workflows `propose, explore, apply, update, sync, archive`" — [CLI reference](https://github.com/Fission-AI/OpenSpec/blob/main/docs/cli.md).
- Existing project: "You do not document your whole codebase to start. You write specs only for what you're about to change." `openspec/specs/` "starts nearly empty and accumulates. Each archived change merges its delta in." Existing PRDs are "source material for exploration, not... specs to convert" — [existing projects](https://github.com/Fission-AI/OpenSpec/blob/main/docs/existing-projects.md). "For an existing project, edit the config's `context` field so OpenSpec never overwrites project-specific guidance" — [CLI reference](https://github.com/Fission-AI/OpenSpec/blob/main/docs/cli.md).
- Update: `openspec update` regenerates tool files; `--dry-run` "reports the files an update would add, change or delete, and writes nothing", with `--json`. Staleness check: "skill files record the version that generated them"; command files carry no stamp so contents are compared and "edits to those files count as drift and are overwritten". "generated files are OpenSpec's to own — keep your own instructions elsewhere." — [CLI reference](https://github.com/Fission-AI/OpenSpec/blob/main/docs/cli.md).
- Multi-agent mechanism: generated per-tool files for 30+ tools. Table rows include Claude Code `.claude/skills/openspec-*/SKILL.md` and `.claude/commands/opsx/<id>.md`; Gemini CLI `.gemini/skills/openspec-*/SKILL.md` and `.gemini/commands/opsx/<id>.toml`; Codex `.agents/skills/openspec-*/SKILL.md` with commands "Not generated (skills-only; use `$openspec-*`)" — [supported tools](https://github.com/Fission-AI/OpenSpec/blob/main/docs/supported-tools.md).
- Monorepo and multi-repo: "one `openspec/` directory at the repo root, with domains that map to your packages"; a beta "stores" feature keeps planning in a standalone repo referenced by several code repos — [existing projects](https://github.com/Fission-AI/OpenSpec/blob/main/docs/existing-projects.md), [README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md).
- Telemetry: "OpenSpec collects anonymous usage stats" (command names and version), opt-out by config or `DO_NOT_TRACK=1` — [README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md).

#### BMAD Method (bmad-code-org/BMAD-METHOD, v7.2.1)
- Install: `npx bmad-method` (interactive) or `npx bmad-method install -m method -t claude-code -y`; alternative `npx skills add bmad-code-org/BMAD-METHOD/skills/core-tools --skill '*'`; or native plugin marketplaces (Claude Code `/plugin install bmad-core-tools@bmad`, Codex `codex plugin marketplace add bmad-code-org/bmad-plugins`, Copilot, Qwen, Antigravity). Prerequisites: a skills-capable tool, uv, Node.js 22+, Git — [README](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/README.md).
- Project footprint: after installing skills, the user asks the `bmad` agent to run `bmad setup`, which "installs BMad's runtime configuration and helper scripts under `_bmad/`"; "Skills run Python scripts from the project's `_bmad/scripts/` folder with `uv run`"; customisations live under `_bmad/custom/` "and survive updates"; outputs go to `_bmad-output/` — [install guide](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/docs/start/install-bmad.md), [README](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/README.md).
- Multi-repo: the setup summary asks whether the workspace is a single repo or one of several, and for several "recommends keeping `_bmad/` and the output folder in a common parent folder"; a linked git worktree "uses the main checkout's `_bmad/`" — [install guide](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/docs/start/install-bmad.md).
- Update: `bmad setup` in chat or `npx bmad-method update`, then `bmad setup` to refresh `_bmad/`; `bmad status` / `npx bmad-method status` reports modules and versions. v6 to v7: "Back up `_bmad/` and your BMad output folder... before upgrading" — [README](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/README.md).
- The repo itself carries per-agent hook configs at `.agents/hooks.json`, `.codex/hooks.json`, `.cursor/hooks.json` and `.claude/settings.json` — [repo tree](https://github.com/bmad-code-org/BMAD-METHOD/tree/main).
- Exact `_bmad/` file tree: `UNVERIFIED` (not shown on the fetched pages).

#### Superpowers (obra/superpowers, v7.0.2)
- Install is per harness through each harness's plugin system: Claude Code `/plugin install superpowers@claude-plugins-official`; Codex CLI `/plugins` then search "superpowers"; Gemini CLI `gemini extensions install https://github.com/obra/superpowers` (update with `gemini extensions update superpowers`); also Antigravity, Cursor, Devin CLI, Factory Droid, Copilot CLI, Grok Build, Kimi, OpenCode, Pi, Qwen, Hermes, Muse. "If you use more than one, install Superpowers separately for each one." — [README](https://github.com/obra/superpowers/blob/main/README.md).
- Repo layout (this is the plugin payload, not a project tree): `skills/<name>/SKILL.md` for 15 skills (`brainstorming`, `writing-plans`, `executing-plans`, `subagent-driven-development`, `test-driven-development`, `systematic-debugging`, `verification-before-completion`, `requesting-code-review`, `receiving-code-review`, `using-git-worktrees`, `finishing-a-development-branch`, `dispatching-parallel-agents`, `using-superpowers`, `writing-skills`, `diagnosing-superpowers`); per-harness manifests `.claude-plugin/`, `.codex-plugin/plugin.json`, `.cursor-plugin/`, `.antigravity-plugin/`, `.devin-plugin/`, `.kimi-plugin/`, `.muse-plugin/`, `.hermes-plugin/`, `.opencode/plugins/superpowers.js`, `.pi/extensions/superpowers.ts`, `gemini-extension.json`, `GEMINI.md`, `AGENTS.md`; `hooks/hooks.json`, `hooks/hooks-cursor.json`, `hooks/run-hook.cmd`, `hooks/session-start` — [repo tree](https://github.com/obra/superpowers/tree/main).
- What it writes into the user's project: design docs at `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md` ("committed") and plans at `docs/superpowers/plans/YYYY-MM-DD-<feature-name>.md` — [brainstorming skill](https://github.com/obra/superpowers/blob/main/skills/brainstorming/SKILL.md), [writing-plans skill](https://github.com/obra/superpowers/blob/main/skills/writing-plans/SKILL.md).
- Multi-agent mechanism (single source plus thin adapter): "Skills (harness-agnostic). Everything in `skills/` is the source of truth, shared verbatim by every harness. Skills are written to describe *actions*... and never name a specific tool." Per harness there is a tool-mapping file `skills/using-superpowers/references/<harness>-tools.md` and a bootstrap that injects `using-superpowers/SKILL.md` at session start. "**The bootstrap is the entire integration.** Without it, the skill files are inert" — [porting guide](https://github.com/obra/superpowers/blob/main/docs/porting-to-a-new-harness.md).
- The only hook in `hooks/hooks.json` is `SessionStart` (matcher `startup|clear|compact`) running `hooks/run-hook.cmd session-start`, with separate `command` and `powershell` entries — [hooks.json](https://github.com/obra/superpowers/blob/main/hooks/hooks.json).
- Behaviour on a non-empty repo: not applicable at install time (nothing is written into the project until a skill saves a spec or plan). Uninstall story: `UNVERIFIED` (not on fetched pages; presumably the host's plugin manager).

#### GSD Core (open-gsd/gsd-core, v1.24.0; successor to get-shit-done)
- Install: `npx @opengsd/gsd-core@latest`; "The installer prompts for your runtime... and whether to install globally or locally. The installer is required for cross-runtime compatibility — do not copy files from `agents/` or `commands/` directly." Then `/gsd-new-project` (greenfield) or `/gsd-onboard` (existing codebase) — [README](https://github.com/open-gsd/gsd-core/blob/next/README.md).
- Flags: per-runtime (`--claude`, `--codex`, `--opencode`, `--cursor`, `--copilot`, ...), `--global` / `--local`, `--uninstall`, plus `*_CONFIG_DIR` environment overrides. Codex: "Skills land in `~/.codex/skills/gsd-*/SKILL.md`. Agents are written as standalone `~/.codex/agents/gsd-*.toml` files, which Codex auto-discovers"; hooks are registered and "removed cleanly on `--uninstall`"; Windows installs "emit a `commandWindows` field pointing to the `.cmd` shim" — [install guide](https://github.com/open-gsd/gsd-core/blob/next/docs/how-to/install-on-your-runtime.md).
- Installer design: `bin/install.js` (about 10,700 lines) does runtime detection, location selection, file deployment, per-runtime content transformation, path normalisation ("Replaces `~/.claude/` paths with runtime-specific paths"), settings integration, "Patch backup — ...backs up locally modified files to `gsd-local-patches/` for `/gsd-update --reapply`", "Manifest tracking — Writes `gsd-file-manifest.json` for clean uninstall" (records `runtime`, `scope` and `manifestVersion`), and uninstall mode — [architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md).
- Shared instruction files are merged, not replaced: for Cline it "Merges GSD instructions into `~/.agents/AGENTS.md`... The block is marker-delimited, so your own `AGENTS.md` content (and other tools' entries) is preserved, and `--uninstall` strips only the GSD block"; for Copilot local installs it writes `AGENTS.md` at the repo root and removes it on uninstall with "user-authored content preserved" — [install guide](https://github.com/open-gsd/gsd-core/blob/next/docs/how-to/install-on-your-runtime.md).
- Project data lives in `.planning/` (tree in section 3). Windows handling: "`windowsHide` on child processes, EPERM/EACCES protection on protected directories, path separator normalization"; WSL detection — [architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md).
- Also installable as a Claude Code plugin (`.claude-plugin/plugin.json`), described as additive to the npm installer; the plugin path lacks the statusline-fed context warnings — [install guide](https://github.com/open-gsd/gsd-core/blob/next/docs/how-to/install-on-your-runtime.md).

#### beads (gastownhall/beads, v1.4.0)
- Install: a system-wide `bd` CLI ("don't clone this repo into your project"), then `bd init` in the project; other methods include an install script, `go install` and source — [README](https://github.com/gastownhall/beads/blob/main/README.md).
- `bd init` will "Create `.beads/` directory and embedded Dolt database", import existing issues from git, and "Install git hooks (skip with `--skip-hooks`)" — [quickstart](https://github.com/gastownhall/beads/blob/main/docs/getting-started/quickstart.md). It "creates or updates `AGENTS.md` by default... and also installs the project Claude Code, Codex, and Cursor integrations unless you pass `--skip-agents` or `--stealth`" — [README](https://github.com/gastownhall/beads/blob/main/README.md).
- Per-agent setup: `bd setup codex` ("installs skill, AGENTS.md guidance, and hooks"), `bd setup claude` ("installs hooks/settings"), `bd setup factory`; `bd onboard` prints a snippet for unsupported agents. The minimal AGENTS.md section is two lines: run `bd prime`, and use `bd ready`, `bd show <id>`, `bd update <id> --claim`, `bd close <id>` — [README](https://github.com/gastownhall/beads/blob/main/README.md).
- Modes: `bd init --stealth` ("use Beads locally without committing files to the main repo"); `bd init --contributor` routes planning issues to a separate repo such as `~/.beads-planning`; `bd init --server` for multi-writer. Git-free use via `BEADS_DIR=/path/.beads` — [README](https://github.com/gastownhall/beads/blob/main/README.md).
- Storage paths: `.beads/embeddeddolt/` (default) or `.beads/dolt/` (server); `.beads/issues.jsonl` export; `.beads/config.yaml`, `.beads/metadata.json`, `.beads/.env` — [README](https://github.com/gastownhall/beads/blob/main/README.md).
- Upgrade: binary upgrade then, when crossing a schema version, `bd migrate schema` and `bd dolt push`; a "Schema Version Guard" section exists — [README](https://github.com/gastownhall/beads/blob/main/README.md). Uninstall procedure: `UNVERIFIED`.

#### Task Master (eyaltoledano/claude-task-master, task-master-ai@0.43.1)
- Install: as an MCP server (`claude mcp add taskmaster-ai -- npx -y task-master-ai`, or editor `mcp.json` entries) or CLI (`npx task-master init`, `task-master init --rules cursor,windsurf,vscode`). Needs at least one model-provider API key unless using Claude Code or Codex CLI OAuth — [README](https://github.com/eyaltoledano/claude-task-master/blob/main/README.md).
- Installed structure as documented in the shipped agent guide — [assets/AGENTS.md](https://github.com/eyaltoledano/claude-task-master/blob/main/assets/AGENTS.md):

```
├── .taskmaster/
│   ├── tasks/              # Task files directory
│   │   ├── tasks.json      # Main task database
│   │   ├── task-1.md      # Individual task files
│   │   └── task-2.md
│   ├── docs/              # Documentation directory
│   │   ├── prd.md         # Product requirements (.md recommended)
│   ├── reports/           # Analysis reports directory
│   │   └── task-complexity-report.json
│   ├── templates/         # Template files
│   │   └── example_prd.md  # Example PRD template (.md recommended)
│   └── config.json        # AI models & settings
├── .claude/
│   ├── settings.json      # Claude Code configuration
│   └── commands/         # Custom slash commands
├── .env                  # API keys
├── .mcp.json            # MCP configuration
└── CLAUDE.md            # This file - auto-loaded by Claude Code
```

- The repo's own dogfood folder also holds `.taskmaster/state.json` and `.taskmaster/CLAUDE.md`; rule assets shipped include `assets/AGENTS.md`, `assets/GEMINI.md`, `assets/.windsurfrules` — [repo tree](https://github.com/eyaltoledano/claude-task-master/tree/main/.taskmaster).
- Behaviour on existing files, upgrade and uninstall: `UNVERIFIED`.

#### Anthropic autonomous-coding quickstart (anthropics/claude-quickstarts)
- Not an installer: "A minimal harness demonstrating long-running autonomous coding with the Claude Agent SDK" using "a two-agent pattern (initializer + coding agent)". Harness files: `agent.py`, `autonomous_agent_demo.py`, `client.py`, `progress.py`, `prompts.py`, `security.py`, `prompts/{app_spec.txt,initializer_prompt.md,coding_prompt.md}`. Generated project files: `feature_list.json` ("Test cases (source of truth)"), `app_spec.txt`, `init.sh`, `claude-progress.txt` — [README](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/README.md).

#### Conductor (gemini-cli-extensions/conductor, v0.4.1)
- Install: Antigravity `agy plugins install https://github.com/gemini-cli-extensions/conductor`; Claude Code `/plugin marketplace add gemini-cli-extensions/conductor` then `/plugin install conductor`; developer mode by symlink (`ln -sfn "$(pwd)" ~/.gemini/config/plugins/conductor`) or workspace-level `.agents/plugins/conductor`. Uninstall commands are documented for each — [README](https://github.com/gemini-cli-extensions/conductor/blob/main/README.md).
- Repo payload: `plugin.json`, `.claude-plugin/marketplace.json`, `rules/conductor_antigravity.md`, six skills (`conductor-setup`, `conductor-new-track`, `conductor-implement`, `conductor-status`, `conductor-revert`, `conductor-review`) — [repo tree](https://github.com/gemini-cli-extensions/conductor/tree/main).
- Project artifacts: setup generates `conductor/product.md`, `conductor/product-guidelines.md`, `conductor/tech-stack.md`, `conductor/workflow.md`, `conductor/code_styleguides/`, `conductor/tracks.md`; each track adds `conductor/tracks/<track_id>/{spec.md,plan.md,metadata.json}`. It advertises "Intelligent initialization for both new (Greenfield) and existing (Brownfield) projects" — [README](https://github.com/gemini-cli-extensions/conductor/blob/main/README.md).

#### Agent OS (buildermethods/agent-os, v3.0.0)
- v3 is small: five Claude Code commands (`discover-standards`, `index-standards`, `inject-standards`, `plan-product`, `shape-spec`), `config.yml` (`version: 3.0`, `default_profile: default`, optional profile inheritance), `profiles/default/global/tech-stack.md`, and three shell scripts — [repo tree](https://github.com/buildermethods/agent-os/tree/main), [config.yml](https://github.com/buildermethods/agent-os/blob/main/config.yml).
- Installer: `scripts/project-install.sh` (bash only) with `--profile <name>`, `--commands-only` ("Only update commands, preserve existing standards") and `--verbose`. It creates `agent-os/standards/` in the project and copies commands to `.claude/commands/agent-os/`. If `agent-os/standards` exists it warns "This will overwrite your existing standards with standards from the '<profile>' profile" and asks for confirmation — [project-install.sh](https://github.com/buildermethods/agent-os/blob/main/scripts/project-install.sh). `scripts/sync-to-profile.sh` pushes project standards back to a profile — [repo tree](https://github.com/buildermethods/agent-os/tree/main/scripts).
- README positions it as working "alongside Claude Code, Cursor, Antigravity, and other AI tools" — [README](https://github.com/buildermethods/agent-os/blob/main/README.md). Only `.claude/commands/` installation was seen in the script.

#### Kiro specs and steering (kiro.dev; product, not an installable kit)
- Specs consist of three files: `requirements.md` (or `bugfix.md` for bugfix specs), `design.md`, `tasks.md`. There are Feature Specs (requirements-first or design-first variants) and Bugfix Specs. Page last updated 2026-11-15 — [Kiro specs docs](https://kiro.dev/docs/specs/).
- Steering: workspace `.kiro/steering/`, global `~/.kiro/steering/` (workspace wins on conflict); default files `product.md`, `tech.md`, `structure.md`; front-matter inclusion modes `inclusion: always`, `inclusion: fileMatch` with `fileMatchPattern`, `inclusion: manual` (referenced as `#steering-file-name`), `inclusion: auto` with `name` and `description`; `AGENTS.md` is supported at workspace root, subdirectories and the global location and is always included; file references use `#[[file:<relative_file_name>]]` — [Kiro steering docs](https://kiro.dev/docs/steering/).
- The `.kiro/specs/<name>/` location and EARS notation were not on the fetched page: `UNVERIFIED`.

#### AWS AI-DLC (awslabs/aidlc-workflows, v2.12.0)
- Tagline "AI-DLC - one core, many harnesses": "One harness-neutral core runs natively in Claude Code, Kiro CLI, Kiro IDE, Codex CLI, Cursor, opencode, and GitHub Copilot" — [README](https://github.com/awslabs/aidlc-workflows/blob/main/README.md).
- Install: `curl -fsSL https://github.com/awslabs/aidlc-workflows/releases/latest/download/install.sh | sh` or PowerShell `irm .../install.ps1 | iex`, giving a native `aidlc` command (no Bun or Node needed). Then per project: `aidlc config --harness claude|kiro|kiro-v2|codex|cursor|opencode|copilot` and `aidlc doctor`. A manual-copy channel copies `runtime/<harness>/` into the project — [README](https://github.com/awslabs/aidlc-workflows/blob/main/README.md).
- Windows: installs for the current account, registers the bin directory in User PATH, supports `-NoModifyPath`, and "Windows uninstall removes only the User PATH entry recorded as installer-owned" — [README](https://github.com/awslabs/aidlc-workflows/blob/main/README.md).
- Codex project footprint: `.codex/config.toml` (sets `developer_instructions`), `.codex/onboarding.md`, `.codex/hooks.json`, `.codex/rules/default.rules`, `.codex/trust-seed.toml`, `.agents/skills/`, a root `AGENTS.md` block, and an `aidlc/` workspace folder ("a sibling of .codex/, not inside it"). The manual-copy steps first save the project's own files into `.codex/before-aidlc/` because "The copy replaces `.codex/config.toml`, `.codex/hooks.json` and `.codex/rules/default.rules`". Codex "only discovers a project `.codex/hooks.json` inside" a git repository — [Codex CLI guide](https://github.com/awslabs/aidlc-workflows/blob/main/docs/guide/harnesses/codex-cli.md).
- Lifecycle: `aidlc update`, `aidlc rollback`, `aidlc uninstall` (`--purge`), and a `--dry-run` flag ("Calculate the complete plan without creating the target directory or changing bytes"; the owning subcommand was not confirmed); shell PATH edits are one `BEGIN AI-DLC:PATH` block updated transactionally with the rest preserved — [install and lifecycle](https://github.com/awslabs/aidlc-workflows/blob/main/docs/guide/18-install-and-lifecycle.md).
- Core source layout: `core/agents/*.md` (14 agents), `core/aidlc-common/{conductor.md,protocols/,stages/}`, `core/hooks/*.ts` (about 20 hooks) — [repo tree](https://github.com/awslabs/aidlc-workflows/tree/main/core).

#### HumanLayer: advanced context engineering (ACE) and 12-factor agents
- ACE is an essay repo (`ace-fca.md`, `wsff.md`, benchmark write-ups), not a kit; no licence is declared — [repo](https://github.com/humanlayer/advanced-context-engineering-for-coding-agents).
- The essay describes a research, plan, implement flow with artifacts under `thoughts/shared/research/` and `thoughts/shared/plans/` (example links in the essay) and links prompt files at `humanlayer/humanlayer/.claude/commands/{research_codebase,create_plan,implement_plan}.md` — [ace-fca.md](https://github.com/humanlayer/advanced-context-engineering-for-coding-agents/blob/main/ace-fca.md).
- 12-factor agents is a set of principles for LLM applications in general, not a coding-agent kit. The factors are: 1 Natural Language to Tool Calls; 2 Own your prompts; 3 Own your context window; 4 Tools are just structured outputs; 5 Unify execution state and business state; 6 Launch/Pause/Resume with simple APIs; 7 Contact humans with tool calls; 8 Own your control flow; 9 Compact Errors into Context Window; 10 Small, Focused Agents; 11 Trigger from anywhere, meet users where they are; 12 Make your agent a stateless reducer; plus an appendix "Factor 13: Pre-fetch all the context you might need". Licensing: "All content and images are licensed under a CC BY-SA 4.0 License" and "Code is licensed under the Apache 2.0 License" — [12-factor-agents README](https://github.com/humanlayer/12-factor-agents/blob/main/README.md).
- Those linked prompt paths are not present in the current `humanlayer/humanlayer` tree; a path search of the head tree found only `apps/riptide-rpi-claude-plugin/skills/implement-plan/...` and `apps/riptide-pi-extension/skills/implement-plan/...` — [humanlayer tree](https://github.com/humanlayer/humanlayer/tree/main/apps).

#### Ruler and rulesync (one source, many agents)
- Ruler: `ruler init` creates `.ruler/`, `.ruler/AGENTS.md` and `.ruler/ruler.toml`; `ruler apply` concatenates rule files (a repo-root `AGENTS.md` first, then `.ruler/AGENTS.md`, then other `.ruler/**/*.md` in sorted order) and writes each agent's file. Mapping table examples: Codex CLI rules `AGENTS.md`, MCP `.codex/config.toml`, skills `.agents/skills/`, subagents `.codex/agents/` (`.toml`); Claude Code `CLAUDE.md`, `.mcp.json`, `.claude/skills/`, `.claude/agents/`; Gemini CLI `AGENTS.md`, `.gemini/settings.json`, `.gemini/skills/` — [Ruler README](https://github.com/intellectronica/ruler/blob/main/README.md).
- Ruler safety features: `.bak` backups (configurable), automatic `.gitignore` entries for generated files (or `.git/info/exclude`), MCP merge strategy `merge` or `overwrite`, nested `.ruler/` directories for sub-projects, and a `ruler revert` command that "restores files from backups (`.bak` files) when available, or removes generated files that didn't exist before" — [Ruler README](https://github.com/intellectronica/ruler/blob/main/README.md).
- rulesync: "automatically generates configuration files for various AI development tools from unified AI rule files"; source of truth in `.rulesync/`; `rulesync generate --targets "*" --features "*"`; `rulesync import --targets claudecode|cursor|copilot` pulls existing agent files into `.rulesync/**`; `rulesync fetch <owner/repo>` installs skills; feature matrix columns are rules, ignore, mcp, models, commands, subagents, skills, hooks, permissions, checks, workflows — [rulesync README](https://github.com/dyoshikawa/rulesync/blob/main/README.md).
- rulesync's README doubles as a churn log of agent tools: Firebender shut down 2026-10-31, Roo Code final release 2026-05-15 and archived, Kiro split into `kiro-cli` and `kiro-ide` because of diverging formats — [rulesync README](https://github.com/dyoshikawa/rulesync/blob/main/README.md).

#### claude-code-harness (Chachamaru127, v5.16.0) and codex-harness (revfactory)
- claude-code-harness: install in Claude Code with `/plugin marketplace add Chachamaru127/claude-code-harness`, `/plugin install harness@claude-code-harness-marketplace`, then `/harness-setup`, which "prepares the project's instructions and checks. Review any proposed project changes before accepting them." Supports Claude Code, Codex CLI (`$harness-plan` form), Cursor and Grok. A migration guide exists for existing setups and a plugin-ID rename — [README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md).
- codex-harness: `codex plugin marketplace add https://github.com/revfactory/codex-harness.git`, `codex plugin add codex-harness@codex-harness`, then `$harness <task>` in the target project. "Plugin installation alone does **not** create project files; explicit invocation builds the project" harness. Optional scripted install: `python3 scripts/install.py --target <path> --dry-run`, then without `--dry-run`, then `python3 scripts/validate.py --project <path>`; it "merges supported project configuration forms and the `AGENTS.md` pointer while preserving existing content" (Python 3.11+, standard library only). Checked against Codex CLI 0.153.4 — [README](https://github.com/revfactory/codex-harness/blob/main/README.md).
- codex-harness layout — [README](https://github.com/revfactory/codex-harness/blob/main/README.md):

```
AGENTS.md                         Project entry point
.codex/config.toml                Project subagent settings
.codex/agents/*.toml               Five native seed agents
skills/harness/                   Single physical skill source
  SKILL.md                        Canonical harness-building workflow
  references/                     Patterns, handoffs, examples, QA guidance
  scripts/create_agent.py         Create a project agent safely
  scripts/validate.py             Structural and run completion validation
  scripts/run.py                  Run state, refreshed context, agent lifecycle
  scripts/communication.py        Explicit collaboration event log
.agents/skills/harness             Symlink → ../../skills/harness
.codex-plugin/plugin.json         Plugin manifest; skills = "./skills/"
.agents/plugins/marketplace.json  Installable repository marketplace
.harness/runs/<run-id>/            Runtime plans, packets, results, agent registry
_workspace/communications/         Explicit message JSONL logs and optional exports
```

- "The installer follows that alias and copies regular files into the target project's `.agents/skills/harness/`; the installed project needs no symlink." — [README](https://github.com/revfactory/codex-harness/blob/main/README.md).

### Inferences
- Installer mechanisms fall into five families: (a) persistent CLI that scaffolds and later upgrades (Spec Kit, OpenSpec, beads, AI-DLC, Ruler, rulesync, Task Master); (b) `npx` one-shot installer (GSD Core, BMAD); (c) host plugin marketplace (Superpowers, Conductor, claude-code-harness, codex-harness, optionally BMAD and GSD); (d) shell script copy (Agent OS); (e) AI-run prompt or skill that builds the project files on first invocation (OpenSpec's setup prompt, BMAD `bmad setup`, `/harness-setup`, `$harness`). A harness "that an AI installs" maps to (e), ideally backed by a deterministic script as in codex-harness (`install.py --dry-run` plus `validate.py`).
- For non-empty repos the safest observed combination is: require or recommend a clean git baseline (Spec Kit), dry-run first (OpenSpec, AI-DLC, codex-harness), marker-delimited blocks in shared files (GSD, AI-DLC), backups of anything replaced (Ruler `.bak`, AI-DLC `before-aidlc/`, GSD `gsd-local-patches/`), and a manifest with content hashes so later upgrade and uninstall never clobber user edits (Spec Kit, GSD).
- Symlinks are avoided in installed projects: Spec Kit and codex-harness both state they write real files for Codex, and Conductor uses symlinks only for developer mode. That matters on Windows, where symlink creation often needs elevated rights.
- Three projects ship three script flavours or Windows shims specifically for Windows (Spec Kit bash/PowerShell/Python, Superpowers `run-hook.cmd`, GSD `.cmd` shim with `commandWindows`). Agent OS (bash only) is the counter-example.
- For the multi-project parent-directory case, Spec Kit's "nearest marker folder wins" rule plus an environment variable to target a member project is the clearest precedent; BMAD's "shared `_bmad/` in a common parent" is the alternative model.

### Gaps
- Exact post-install trees were not captured for BMAD (`_bmad/`), claude-code-harness (project files written by `/harness-setup`), Task Master on a real init, or Superpowers inside each host's plugin directory. No installer was executed.
- Uninstall procedures were not found for beads, Task Master, Agent OS, Superpowers and claude-code-harness.
- Spec Kit's manifest path and saved fields were read from source (section 3), but no real manifest file was inspected and the ownership-mode field seen in the source was not traced.
- Gemini CLI support in Conductor could not be confirmed from the current README, which documents only Antigravity and Claude Code.
- OpenSpec docs are internally inconsistent on command names (`/opsx:*` in `existing-projects.md`, `/openspec-*` in the README); Spec Kit's monorepo guide still shows `/speckit.specify` while the README shows `/speckit-specify`.

## 3. How does each represent state?

### Takeaway
State representations range from Markdown checklists (Spec Kit `tasks.md`, OpenSpec `tasks.md`, Superpowers plans) through a front-matter-backed living file plus handoff JSON (GSD), a per-intent state file with an append-only audit trail (AI-DLC), JSON task or feature lists (Task Master, Anthropic), to a versioned SQL graph (beads). The recurring split is "current position" (one small file read at every session start) versus "history" (per-change or per-phase folders that are archived when done).

### Cited Findings

#### Spec Kit
- Task line format in `tasks-template.md`: "`[ID] [P?] [Story] Description`", where "**[P]**: Can run in parallel (different files, no dependencies)" and "**[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)"; tasks are checkboxes such as `- [ ] T001 Create project structure per implementation plan`, grouped into "Phase 1: Setup", "Phase 2: Foundational (Blocking Prerequisites)" and then per user story — [tasks template](https://github.com/github/spec-kit/blob/main/templates/tasks-template.md).
- Per-feature inputs named in the template: `plan.md` (required), `spec.md` (required for user stories), `research.md`, `data-model.md`, `contracts/`, under `specs/[###-feature-name]/` — [tasks template](https://github.com/github/spec-kit/blob/main/templates/tasks-template.md).
- Current-feature pointer: `.specify/feature.json`, git-ignored as machine-local, overridable by `SPECIFY_FEATURE_DIRECTORY`; `SPECIFY_FEATURE_NO_PERSIST` exists because with concurrent agents "each invocation's persist step can overwrite another agent's pinned feature directory" — [core commands](https://github.com/github/spec-kit/blob/main/docs/overview/core.md).
- Constitution is resolved at run time, not copied: "`plan`, `tasks`, and `analyze` read `.specify/memory/constitution.md` live on every run... The governed templates carry a pointer, not a copy" — [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md).
- Install state: `.specify/integration.json` plus one hash manifest per integration at `.specify/integrations/<key>.manifest.json`, whose saved fields are `integration`, `version`, `installed_at` and `files` (a map of relative path to SHA-256 hex); absolute paths, `..` segments and symlinked paths are refused — [integrations/manifest.py](https://github.com/github/spec-kit/blob/main/src/specify_cli/integrations/manifest.py). `specify integration status` "reports the default integration, all installed integrations, and any modified or missing managed files" — [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md).
- Bug and assessment extensions use slug-keyed folders with terminal verdicts: `verified | partial | failed`, and `go | needs-clarification | kill` — [README](https://github.com/github/spec-kit/blob/main/README.md).

#### OpenSpec
- Two-folder model: `specs/` is "The source of truth... how your system currently behaves"; `changes/` holds proposals; "When a change is complete, its specs merge into the main `specs/` directory" and the change moves to `openspec/changes/archive/YYYY-MM-DD-<name>/` — [getting started](https://github.com/Fission-AI/OpenSpec/blob/main/docs/getting-started.md), [README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md).
- Delta spec format: sections `## ADDED Requirements`, `MODIFIED`, `REMOVED`; each `### Requirement:` uses SHALL/MUST wording with `#### Scenario:` blocks in WHEN/THEN form — [README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md), [getting started](https://github.com/Fission-AI/OpenSpec/blob/main/docs/getting-started.md).
- The workflow itself is data: `schemas/spec-driven/schema.yaml` (`name: spec-driven`, `version: 1`) lists `artifacts`, each with `id`, `generates`, `description`, `template`, `instruction`, `requires` (dependency list). Artifact order is proposal, specs, design, tasks. Templates sit in `schemas/spec-driven/templates/{proposal,spec,design,tasks}.md` — [schema.yaml](https://github.com/Fission-AI/OpenSpec/blob/main/schemas/spec-driven/schema.yaml).
- Project config `openspec/config.yaml` has `schema:`, a free-text `context:` block and per-artifact `rules:` (`specs`, `tasks`, `design`) — [OpenSpec's own config](https://github.com/Fission-AI/OpenSpec/blob/main/openspec/config.yaml).
- Per-change metadata file `.openspec.yaml` can set `skip_specs: true` for refactor, tooling or docs changes — [schema.yaml](https://github.com/Fission-AI/OpenSpec/blob/main/schemas/spec-driven/schema.yaml).

#### GSD Core
- "All state lives in `.planning/` as human-readable Markdown and JSON. No database, no server, no external dependencies." — [architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md).
- Directory layout (abridged from the reference; optional entries omitted are `research/`, `intel/`, `quick/`, `threads/`, `seeds/`, `debug/`, `spikes/`, `sketches/`, `deliberations/`, `async-jobs/`, `ui-reviews/`) — [planning artifacts](https://github.com/open-gsd/gsd-core/blob/next/docs/reference/planning-artifacts.md):

```
.planning/
├── PROJECT.md                          # Project identity and core value
├── ROADMAP.md                          # Milestone + phase listing with goals
├── REQUIREMENTS.md                     # Numbered acceptance criteria
├── STATE.md                            # Living position tracker
├── config.json                         # Workflow and model configuration
├── MILESTONES.md                       # Milestone archive (optional)
├── BACKLOG.md                          # Deferred and future work (optional)
├── LEARNINGS.md                        # Accumulated cross-phase learnings (optional)
├── DECISIONS-INDEX.md                  # Rolling summary of prior decisions (optional)
├── HANDOFF.json                        # Machine-readable pause state (transient)
├── codebase/                           # STACK, INTEGRATIONS, ARCHITECTURE, STRUCTURE, CONVENTIONS, TESTING, CONCERNS
├── onboarding/SUMMARY.md               # Brownfield onboarding summary (optional)
├── phases/
│   └── <NN>-<slug>/
│       ├── <NN>-CONTEXT.md             # Implementation decisions (discuss-phase)
│       ├── <NN>-DISCUSSION-LOG.md
│       ├── <NN>-RESEARCH.md
│       ├── <NN>-VALIDATION.md
│       ├── <NN>-<PP>-PLAN.md           # Executable plan (one per plan)
│       ├── <NN>-<PP>-SUMMARY.md        # Execution record (one per plan)
│       ├── <NN>-VERIFICATION.md        # Phase goal verification report
│       ├── <NN>-UAT.md
│       └── .continue-here.md           # Resume instructions after pause
├── todos/{pending,completed}/
└── .continue-here.md
```

- `STATE.md` front matter (generated from a schema in `src/state-md-schema.cts`): `gsd_state_version: '1.0'`, `status: planning`, `progress: {total_phases, completed_phases, total_plans, completed_plans, percent}`. Body sections: Project Reference, Current Position (Phase X of Y, Plan A of B, Status, Last activity), Performance Metrics, Accumulated Context (Decisions, Pending Todos, Blockers/Concerns), Deferred Items — [state template](https://github.com/open-gsd/gsd-core/blob/next/gsd-core/templates/state.md).
- `STATE.md` is "Read at the start of every workflow run. Updated after every significant action." — [planning artifacts](https://github.com/open-gsd/gsd-core/blob/next/docs/reference/planning-artifacts.md).
- Session handoff is two files: a machine-readable `HANDOFF*.json` ("Contains the resume point, in-progress context, and continuation instructions, and the `session_id`, `role` and `role_id`... Consumed exactly once — on resume"; role-keyed names such as `HANDOFF.latest.<role_id>.json`, claimed by rename) and a human-readable `.continue-here.md` with "critical anti-patterns, blocking issues, required reading, and the exact command to resume" — [planning artifacts](https://github.com/open-gsd/gsd-core/blob/next/docs/reference/planning-artifacts.md).
- Codebase maps carry `last_mapped_commit` in YAML front matter — [planning artifacts](https://github.com/open-gsd/gsd-core/blob/next/docs/reference/planning-artifacts.md).
- Feature flags: "absent = enabled... If a key is missing from `config.json`, it defaults to `true`" — [architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md).

#### beads
- Work items are rows in a Dolt database with hash-based IDs ("`bd-a1b2`... prevent merge collisions in multi-agent/multi-branch workflows") and dependency edges; `bd ready` lists "tasks with no open blockers"; `bd update <id> --claim` and `bd ready --claim` claim work; `bd close` finishes it — [README](https://github.com/gastownhall/beads/blob/main/README.md).
- Agent memory: `bd remember "a project insight"` stores "project memory that `bd prime` injects later"; `bd prime` prints "agent workflow context and persistent memories" — [README](https://github.com/gastownhall/beads/blob/main/README.md).
- Sync: `bd dolt push` / `bd dolt pull` against `refs/dolt/data` on the git remote; a teammate's `bd bootstrap` "auto-detects the existing database on `refs/dolt/data`, clones it" — [README](https://github.com/gastownhall/beads/blob/main/README.md), [quickstart](https://github.com/gastownhall/beads/blob/main/docs/getting-started/quickstart.md).

#### Task Master
- `tasks.json` is keyed by tag (for example `"master"`) with a `tasks` array; observed fields: `id` (integer), `title`, `description`, `status` (for example `"done"`), `dependencies` (array of ids), `priority` (for example `"high"`), `details`, `testStrategy`, `previousStatus`. A subtasks field is `UNVERIFIED` (the line read was truncated) — [tasks.json in repo](https://github.com/eyaltoledano/claude-task-master/blob/main/.taskmaster/tasks/tasks.json).
- Individual task files are "auto-generated from tasks.json"; `.taskmaster/reports/task-complexity-report.json` holds complexity analysis; `.taskmaster/config.json` holds model configuration — [assets/AGENTS.md](https://github.com/eyaltoledano/claude-task-master/blob/main/assets/AGENTS.md).

#### Anthropic autonomous-coding
- `feature_list.json` is an array of objects with `category` (`"functional"` or `"style"`), `description`, `steps` (array of strings) and `passes` (boolean, all start `false`). The initializer must create "200 detailed end-to-end test cases", "Order features by priority" — [initializer prompt](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/prompts/initializer_prompt.md).
- Immutability rule: "IT IS CATASTROPHIC TO REMOVE OR EDIT FEATURES IN FUTURE SESSIONS. Features can ONLY be marked as passing"; in the coding prompt, "**YOU CAN ONLY MODIFY ONE FIELD: "passes"**" — [initializer prompt](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/prompts/initializer_prompt.md), [coding prompt](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/prompts/coding_prompt.md).
- Session protocol: "Each session runs with a fresh context window. Progress is persisted via `feature_list.json` and git commits." The coding prompt's steps are: Get your bearings (read spec, feature list, `claude-progress.txt`, recent git log, count remaining), start servers, verification test of previously passing features, choose one feature, implement, verify with browser automation, update `feature_list.json`, commit, update progress notes, end session cleanly — [README](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/README.md), [coding prompt](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/prompts/coding_prompt.md).

#### OpenAI ExecPlans
- An ExecPlan has four non-optional living sections: Progress (checklist, with timestamps), Surprises & Discoveries, Decision Log, Outcomes & Retrospective. The skeleton also has Purpose / Big Picture, Context and Orientation, Plan of Work, Concrete Steps, Validation and Acceptance, Idempotence and Recovery, Artifacts and Notes, Interfaces and Dependencies. Each revision must stay self-contained so "a reader should be able to restart from the ExecPlan alone" — [OpenAI cookbook](https://developers.openai.com/cookbook/articles/codex_exec_plans.md).
- In OpenAI's repo layout, plans are split into `docs/exec-plans/active/` and `docs/exec-plans/completed/` with a `tech-debt-tracker.md`; "Small changes use ephemeral lightweight plans. Complex work uses execution plans with progress and decision logs, checked into the repository" — [OpenAI](https://openai.com/index/harness-engineering/).

#### AI-DLC
- Per-intent state file at `aidlc/spaces/<space>/intents/<YYMMDD>-<label>/aidlc-state.md`, "the single source of truth for that intent's workflow progress"; plus an `audit/` folder of shards recording decisions and events ("per-clone shards under `audit/`; no merge conflicts"); `project-description.json`; engine session data under `aidlc/.aidlc-engine/sessions/`. State file and audit shards are committed — [state and audit](https://github.com/awslabs/aidlc-workflows/blob/main/docs/guide/10-state-and-audit.md).
- Division of labour: the state file is read by the orchestrator "for routing and resume"; the audit trail is for "users and auditors (for traceability)"; `aidlc engine audit history` emits the event timeline as JSON — [state and audit](https://github.com/awslabs/aidlc-workflows/blob/main/docs/guide/10-state-and-audit.md).
- README scale claims: "5 phases and 33 stages", "14 agents", "11 workflow profiles", "145-event audit trail" — [README](https://github.com/awslabs/aidlc-workflows/blob/main/README.md).

#### Conductor, claude-code-harness, codex-harness, Superpowers, Kiro, ACE
- Conductor: registry `conductor/tracks.md` plus per-track `spec.md`, `plan.md`, `metadata.json`; track status in the registry uses three markers, `[ ]`, `[~]` (set "Before beginning any work") and `[x]` (set "After all tasks are completed") — [conductor-implement skill](https://github.com/gemini-cli-extensions/conductor/blob/main/skills/conductor-implement/SKILL.md); the agent works through `plan.md` "checking off tasks"; `/conductor:conductor-revert` reverts "a track, phase, or task by analyzing git history" — [README](https://github.com/gemini-cli-extensions/conductor/blob/main/README.md).
- claude-code-harness: `spec.md` and `Plans.md` ("a shared job sheet and checklist"); `/harness-sync` reports "Differences between the recorded plan and observed project state"; `/harness-work --resume latest` "recovers the recorded plan, changes, check results, and remaining work". It warns that "The progress percentage counts recorded tasks. It is not the percentage of features proven to work." — [README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md).
- codex-harness: `.harness/runs/<run-id>/` holds "Runtime plans, packets, results, agent registry"; `_workspace/communications/<run-id>.jsonl` is an explicit message log; each child gets "a refreshed packet with the project root, stable input fingerprints, decisions, skills, ownership, dependencies, and acceptance criteria" — [README](https://github.com/revfactory/codex-harness/blob/main/README.md).
- Superpowers: date-prefixed Markdown files only; plan steps "use checkbox (`- [ ]`) syntax for tracking", with a five-step TDD pattern per task (write failing test, run to verify it fails, implement, run to verify it passes, commit) — [writing-plans skill](https://github.com/obra/superpowers/blob/main/skills/writing-plans/SKILL.md).
- Kiro: the task UI reads `tasks.md` and marks tasks in progress or completed; when running all tasks it groups independent tasks into dependency-based "waves" — [Kiro specs docs](https://kiro.dev/docs/specs/).
- ACE: research and plan documents are timestamped Markdown under `thoughts/shared/research/` and `thoughts/shared/plans/` (for example `2025-08-05_05-15-59_baml_test_assertions.md`) — [ace-fca.md](https://github.com/humanlayer/advanced-context-engineering-for-coding-agents/blob/main/ace-fca.md).

### Inferences
- A minimal common schema across the projects is: (1) a registry of work units (tracks.md, ROADMAP.md, `changes/`, `specs/NNN-*`), (2) one plan per unit with checkbox tasks carrying stable IDs and dependency or parallel markers, (3) one small "where am I" file with machine-readable front matter, (4) an append-only log of decisions and surprises, (5) a transient handoff note that is consumed on resume, (6) an archive location for finished units.
- Stable IDs matter. Spec Kit's task IDs (T001), GSD's `<NN>-<PP>` naming, beads' hash IDs and Spec Kit issue #4065 ("Stable, block-allocated identifiers (FR/SC/T/CHK) so edits never force a renumber") all point the same way.
- Two projects explicitly protect state against concurrent agents: Spec Kit's `SPECIFY_FEATURE_NO_PERSIST`, and GSD's role-keyed handoff files claimed by rename. A harness that may be run by Codex, Claude Code and Gemini CLI on the same checkout needs an equivalent.
- The Anthropic rule (only the `passes` field may change) and OpenSpec's delta format are two different answers to the same risk: an agent quietly rewriting the definition of done.
- beads' move from JSONL-in-git to Dolt, and the issue titles it drew (section 5), suggest that a database dependency is a poor fit for a zero-dependency installable folder; plain files remain the common denominator.

### Gaps
- No project examined ships an ADR template as a first-class installed artifact; decisions are recorded in a table in `PROJECT.md` and `DECISIONS-INDEX.md` (GSD), a Decision Log section (OpenAI ExecPlan) or `design.md` (OpenSpec, Kiro). GSD Core's own repo has `docs/adr/`, but that is the project's own record, not a user template.
- Conductor's `metadata.json` schema and task-level markers inside `plan.md`, Task Master's `state.json` schema, and the full `aidlc-state.md` format were not read.
- GSD's `config.json` keys and `HANDOFF.json` field list were not captured verbatim.

## 4. What verification and quality-gate mechanisms do they provide?

### Takeaway
Gates come in three strengths: prompt-level rules (Superpowers' "Iron Law", Anthropic's regression re-test), structured review artifacts and verdicts (Spec Kit `analyze`/`converge`, GSD `VERIFICATION.md` and UAT, OpenSpec `validate`), and hook-enforced blocks (AI-DLC state-transition and approval guards, claude-code-harness guardrail engine, GSD security hooks). OpenAI's approach adds a fourth: repository-level linters, structural tests and recurring "doc-gardening" agents.

### Cited Findings
- Superpowers `verification-before-completion`: "NO COMPLETION CLAIMS WITHOUT FRESH VERIFICATION EVIDENCE"; "Evidence before claims, always"; includes a rationalisation table (for example "'I'm confident' | Confidence ≠ evidence") — [skill](https://github.com/obra/superpowers/blob/main/skills/verification-before-completion/SKILL.md). The methodology "emphasizes true red/green TDD, YAGNI... and DRY" and uses subagent-driven development "inspecting and reviewing their work" — [README](https://github.com/obra/superpowers/blob/main/README.md).
- Spec Kit: `/speckit-clarify`, `/speckit-analyze` ("the dedicated drift checker" against the constitution), `/speckit-converge` ("Repeat implement and converge until convergence reports `Converged`"), a checklist template, and a "Constitution Check" gate filled from the live constitution on each `/plan` run — [README](https://github.com/github/spec-kit/blob/main/README.md), [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md), [existing projects](https://github.com/github/spec-kit/blob/main/docs/how-to/existing-projects.md). Extensions can register hooks that "Run extension commands before or after Spec Kit commands" and react to "coding-agent lifecycle events" — [README](https://github.com/github/spec-kit/blob/main/README.md).
- OpenSpec: `openspec validate` checks "changes and specs for structural issues, and check[s] a change's MODIFIED requirements against the main specs they would replace"; it "rejects a change with zero deltas unless the change's `.openspec.yaml` sets `skip_specs: true`"; an `openspec-verify-change` skill exists in the expanded profile — [CLI reference](https://github.com/Fission-AI/OpenSpec/blob/main/docs/cli.md), [schema.yaml](https://github.com/Fission-AI/OpenSpec/blob/main/schemas/spec-driven/schema.yaml), [README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md).
- GSD Core "Defense in Depth": "Plans are verified before execution (plan-checker agent)"; "Execution produces atomic commits per task"; "Post-execution verification checks against phase goals"; "UAT provides human verification as final gate" — [architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md).
- GSD drift checks: a "Post-Execute Codebase Drift Gate" compares new structure against `.planning/codebase/STRUCTURE.md`; a "plan drift guard (`plan_review.source_grounding`)... verifies symbol references in generated plans against live source before execution" — [architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md).
- GSD hooks: a context monitor (PostToolUse) that warns at configurable remaining-context thresholds and is "advisory"; SessionStart update check; hook files in the repo include `gsd-prompt-guard.js`, `gsd-read-guard.js`, `gsd-read-injection-scanner.js`, `gsd-agent-isolation-guard.js`, `gsd-phase-boundary.sh`, `gsd-pause-hook.js`. "Advisory hooks wrap in try/catch and exit silently on error; enforcement hooks take the crash policy they declare" — [architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md), [hooks folder](https://github.com/open-gsd/gsd-core/tree/next/hooks).
- AI-DLC: hook sources include `aidlc-plan-approval-guard.ts`, `aidlc-state-transition-guard.ts`, `aidlc-review-freeze.ts`, `aidlc-reviewer-scope.ts`, `aidlc-run-sensors.ts`, `aidlc-validate-state.ts`, `aidlc-write-audit-log.ts`, `runtime-integrity.ts`; the README promises "Human approval gates and source-bound review evidence" and 2 reviewer agents; `aidlc doctor` checks a configured project — [core/hooks](https://github.com/awslabs/aidlc-workflows/tree/main/core/hooks), [README](https://github.com/awslabs/aidlc-workflows/blob/main/README.md).
- claude-code-harness: `/harness-review` gives "Findings from a reviewer separate from the implementation"; "Serious findings block completion; minor suggestions can remain". A "Go-native guardrail engine" applies hook rules in two layers: a runtime floor (billing, external sends, secret reads, production deployment, destruction outside the working copy; "there is no global off switch") and configurable guardrails (protected files, direct pushes to main, force pushes, history rewrites). "The assistant must not rewrite protected settings to pass its own check." "Failed checks and exhausted correction limits are reported as unfinished work, with evidence and a next step." — [README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md).
- codex-harness: role sandboxes (`harness_explorer`, `harness_architect`, `harness_reviewer` read-only; `harness_worker`, `harness_qa` workspace-write); the parent "owns final verification"; `validate.py --project . --run <id> --complete` checks run completion — [README](https://github.com/revfactory/codex-harness/blob/main/README.md).
- Anthropic autonomous-coding: every session re-runs "1-2 of the feature tests marked as `"passes": true`" and flips them back to `false` if broken; "ONLY CHANGE "passes" FIELD AFTER VERIFICATION WITH SCREENSHOTS"; a security hook enforces a bash allowlist on top of an OS-level sandbox — [coding prompt](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/prompts/coding_prompt.md), [README](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/README.md).
- OpenAI harness engineering: "Dedicated linters and CI jobs check that the knowledge base is current, cross-linked, and properly structured"; custom linters and structural tests enforce layered dependency rules with error messages that include remediation instructions for agents; a recurring "doc-gardening" agent opens fix-up PRs for stale docs; "golden principles" are enforced by background tasks that update quality grades; `QUALITY_SCORE.md` grades each product domain and layer — [OpenAI](https://openai.com/index/harness-engineering/).
- Conductor: `/conductor:conductor-review` "Reviews completed work against guidelines and the plan" and, if issues are found after completion, adds a "`Review Fixes` tracking phase to `plan.md`" — [README](https://github.com/gemini-cli-extensions/conductor/blob/main/README.md).
- ACE: quality comes from human review placed early: "When you review the research and the plans, you get more leverage than you do when you review the code"; context utilisation is kept "in the 40%-60% range"; "Subagents are about context control" — [ace-fca.md](https://github.com/humanlayer/advanced-context-engineering-for-coding-agents/blob/main/ace-fca.md).
- (Secondary source.) Böckeler notes Spec Kit's checklists act as a "definition of done" that the AI may not fully respect — [martinfowler.com](https://martinfowler.com/articles/exploring-gen-ai/sdd-3-tools.html).

### Inferences
- The projects that claim blocking gates implement them with host hooks, and hooks are the least portable layer: Superpowers needs separate hook files for Claude Code and Cursor, GSD has a separate `gsd-cursor-*` hook set and a Codex `.cmd` shim, AI-DLC notes Codex only discovers project hooks inside a git repo. A generic harness should treat hooks as an optional per-agent adapter and keep a hook-free baseline: a validation script the agent is instructed to run, plus state that records evidence.
- "Evidence recorded in state" is the portable form of a gate: Anthropic's `passes` flag tied to a re-runnable test, claude-code-harness's Acceptance view (passed, failed, unverified per criterion), GSD's `VERIFICATION.md`, Spec Kit's `verified | partial | failed`.
- Drift checks appear in three places and are worth copying as separate checks: plan versus source (GSD source grounding), codebase map versus code (GSD `last_mapped_commit`, OpenAI doc-gardening), and recorded plan versus observed project state (`/harness-sync`).
- Separation of implementer and reviewer is near-universal (Superpowers, AI-DLC, claude-code-harness, codex-harness, GSD plan-checker).

### Gaps
- Whether any project's hooks actually block on failing tests (rather than on protected operations or state transitions) was not confirmed from source; no hook code was read.
- Contents of Spec Kit's `checklist-template.md` and `plan-template.md` gate sections were downloaded but not analysed in detail.
- Codex hook capabilities and event names were taken only from third-party docs (Spec Kit, GSD, AI-DLC); the Codex documentation itself was not fetched.

## 5. Common patterns, and documented failure modes and criticisms

### Takeaway
The shared pattern is "short always-loaded map, deep files loaded on demand, fresh context per unit of work, files as memory". The recurring criticisms are ceremony that does not scale down to small tasks, token and context overhead, Markdown volume that is tedious to review, stale or drifting documents, over-specified plans, sync or merge steps that damage specs, and platform friction on Windows.

### Cited Findings

#### Patterns stated by the projects
- Short map, not an encyclopedia: OpenAI's "one big AGENTS.md" failed because a giant file crowds out the task, "when everything is marked important, nothing is", it goes stale, and a single blob is hard to verify mechanically — [OpenAI](https://openai.com/index/harness-engineering/).
- Fresh context per unit: GSD runs "all heavy research, planning, and execution work in fresh-context subagents while keeping your main session lean" — [GSD README](https://github.com/open-gsd/gsd-core/blob/next/README.md). Anthropic: "Each session runs with a fresh context window" — [README](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/README.md). OpenSpec: "Clear your context before starting implementation" — [OpenSpec README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md).
- Scale the process to the task: Spec Kit ships a `lean` preset and says "Start with the smallest change that meets your needs" — [spec-kit README](https://github.com/github/spec-kit/blob/main/README.md). BMAD v7 has a "Fast Lane (small changes straight to Amelia for Build and Verify)" beside "Full Depth" — [BMAD README](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/README.md). GSD has `/gsd-quick` with its own `quick/` folder — [planning artifacts](https://github.com/open-gsd/gsd-core/blob/next/docs/reference/planning-artifacts.md). OpenAI uses ephemeral plans for small changes — [OpenAI](https://openai.com/index/harness-engineering/).
- Brownfield by increments: OpenSpec ("You write specs only for what you're about to change") and Spec Kit ("Do not make 'document the entire existing system' your first feature") agree — [OpenSpec existing projects](https://github.com/Fission-AI/OpenSpec/blob/main/docs/existing-projects.md), [Spec Kit existing projects](https://github.com/github/spec-kit/blob/main/docs/how-to/existing-projects.md).
- Do not invent rules to fill a template: "Do not invent standards merely to fill the constitution template... unrealistic rules create noise instead of useful constraints" — [Spec Kit existing projects](https://github.com/github/spec-kit/blob/main/docs/how-to/existing-projects.md).
- Pointers, not copies: Spec Kit stopped propagating the constitution into templates because "Propagation duplicated the single source of truth" — [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md).
- Generated files belong to the tool: "generated files are OpenSpec's to own — keep your own instructions elsewhere" — [OpenSpec CLI reference](https://github.com/Fission-AI/OpenSpec/blob/main/docs/cli.md).
- Skills name actions, not tools: "Do **not** edit skill bodies to fit your harness" — [Superpowers porting guide](https://github.com/obra/superpowers/blob/main/docs/porting-to-a-new-harness.md).

#### Criticisms and failure modes
- (Secondary source.) Kiro turned a small bug into 4 user stories with 16 acceptance criteria, "like using a sledgehammer to crack a nut" — [martinfowler.com](https://martinfowler.com/articles/exploring-gen-ai/sdd-3-tools.html).
- (Secondary source.) Spec Kit created "a LOT of markdown files" that were repetitive and tedious to review; the author would "rather review code"; for a 3–5 point feature the process felt like "overkill"; the agent ignored research notes and generated duplicate classes, and at other times followed constitution articles too eagerly; heavy up-front specs can give a "false sense of control" — [martinfowler.com](https://martinfowler.com/articles/exploring-gen-ai/sdd-3-tools.html).
- Competitor framing: OpenSpec calls Spec Kit "Thorough but heavyweight. Rigid phase gates, lots of Markdown, Python setup" and says Kiro means "you're locked into their IDE" — [OpenSpec README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md). This is a rival's marketing claim.
- Self-declared token cost: Conductor's README warns its approach "can lead to increased token consumption, especially in larger projects" — [conductor README](https://github.com/gemini-cli-extensions/conductor/blob/main/README.md).
- Anthropic's quickstart: first session "takes several minutes and may appear to hang"; a full app "typically requires **many hours** of total runtime" — [README](https://github.com/anthropics/claude-quickstarts/blob/main/autonomous-coding/README.md).
- Issue-tracker signals (titles only; issue bodies were not read):
  - Spec Kit: [#167 "How do you upgrade spec-kit"](https://github.com/github/spec-kit/issues/167) (2025-09, 21 comments); [#52 "Initialize specify within existing project"](https://github.com/github/spec-kit/issues/52) (2025-09, 16 comments); [#1174 "Proposal: speckit.tinySpec: a lightweight workflow for small tasks"](https://github.com/github/spec-kit/issues/1174); [#1492 "Excessive Token Usage with Claude Code (Anthropic Pro)"](https://github.com/github/spec-kit/issues/1492); [#1950 "Modular split for constitution files to optimize context size and response speed"](https://github.com/github/spec-kit/issues/1950); [#2612 "Global installation mode — tooling at IDE level, project state at repo level"](https://github.com/github/spec-kit/issues/2612); [#4065 stable identifiers "so edits never force a renumber"](https://github.com/github/spec-kit/issues/4065).
  - OpenSpec: [#911 "open:sync messed up my spec.md files"](https://github.com/Fission-AI/OpenSpec/issues/911); [#2289 "sync-specs skill overwrites an existing ADDED requirement..."](https://github.com/Fission-AI/OpenSpec/issues/2289) (open); [#2033 "Exploration: should OpenSpec stop merging specs deterministically in `openspec archive`?"](https://github.com/Fission-AI/OpenSpec/issues/2033) (open); [#581 "Allow configurable OpenSpec directory name"](https://github.com/Fission-AI/OpenSpec/issues/581); [#752 "`openspec init --global`..."](https://github.com/Fission-AI/OpenSpec/issues/752); [#2243 "openspec-windows-x64.exe is classified by Kaspersky as a high-threat item."](https://github.com/Fission-AI/OpenSpec/issues/2243).
  - Superpowers: [#2530 "v7's brainstorm questions are rather annoying"](https://github.com/obra/superpowers/issues/2530) (open, 50 comments); [#743 "Im seeing slowness in responses since using the skill"](https://github.com/obra/superpowers/issues/743); [#895 "writing-plans: plans over-specify implementation, leaving no room for executor judgment"](https://github.com/obra/superpowers/issues/895); [#1152 "Codex: Implementation of relatively simple plan with subagent-driven development consumes full 5h token budget in a sing..."](https://github.com/obra/superpowers/issues/1152) (open); [#446 "How to know if Superpowers are being invoked?"](https://github.com/obra/superpowers/issues/446); [#275 "[Bug] SessionStart:startup hook error"](https://github.com/obra/superpowers/issues/275).
  - GSD Core: [#5080 "execute-phase: verbatim build-time embeds make the orchestrator's context grow with every dispatch..."](https://github.com/open-gsd/gsd-core/issues/5080) (open); [#4649 "project-skills-discovery reads every SKILL.md unconditionally across 5 agents with no index-size budget"](https://github.com/open-gsd/gsd-core/issues/4649); [#5162 "CI: Windows conformance shard balance regressed"](https://github.com/open-gsd/gsd-core/issues/5162) (open).
  - beads: [#2573 "Moving to dolt pretty much made beads unusable for me"](https://github.com/gastownhall/beads/issues/2573); [#2559 "On system restart, or beads updates, connecting to dolt fails."](https://github.com/gastownhall/beads/issues/2559); [#2938 "Beads feels painful to use"](https://github.com/gastownhall/beads/issues/2938).
  - BMAD: [#511 "big tokens cost"](https://github.com/bmad-code-org/BMAD-METHOD/issues/511); [#2767 "compile-epic-context silently drops reference-only requirements, so design contracts never reach the implementing agent"](https://github.com/bmad-code-org/BMAD-METHOD/issues/2767).
  - Task Master: [#666 "feedback: Licensing Problem: Cannot Add Restrictions to MIT License - Suggest AGPL Instead"](https://github.com/eyaltoledano/claude-task-master/issues/666) (open).
- Windows-specific friction documented by the projects themselves: Spec Kit needs PowerShell 7+ and cannot self-upgrade a running `uv tool` install on Windows — [README](https://github.com/github/spec-kit/blob/main/README.md), [upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md). GSD: a Node upgrade through WinGet removed the versioned Node directory and broke Codex hooks until the `.cmd` shim was changed (#4838) — [install guide](https://github.com/open-gsd/gsd-core/blob/next/docs/how-to/install-on-your-runtime.md). OpenSpec's own config forces cross-platform rules ("never hardcode slashes", "Add Windows CI verification as a task when changes involve file paths") — [config.yaml](https://github.com/Fission-AI/OpenSpec/blob/main/openspec/config.yaml). Superpowers keeps a `docs/windows/` folder and a `run-hook.cmd` wrapper — [repo tree](https://github.com/obra/superpowers/tree/main/docs/windows).
- Duplicate or stale generated commands after upgrades: "Some IDE-based agents (like Kilo Code, Cline) may show **duplicate slash commands** after upgrading"; fix is manual deletion — [Spec Kit upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md).
- Shared directory collisions: Spec Kit notes that "Other integrations also target `.agents/skills/`" and points to shared multi-install rules — [Codex integration](https://github.com/github/spec-kit/blob/main/docs/integrations/codex.md). GSD warns that installing at both global and local scope interacts with Claude Code's trigger-resolution rules — [install guide](https://github.com/open-gsd/gsd-core/blob/next/docs/how-to/install-on-your-runtime.md).
- Ecosystem churn: GSD has had three repositories, two of them now archived (get-shit-done, gsd-2) and one active (gsd-core) — [get-shit-done README](https://github.com/gsd-build/get-shit-done/blob/main/README.md). BMAD v6 to v7 and OpenSpec 1.x to 2.0 both changed command names and layouts — [BMAD README](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/README.md), [OpenSpec README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md). Agent tools themselves disappear (Firebender, Roo Code) — [rulesync README](https://github.com/dyoshikawa/rulesync/blob/main/README.md).

### Inferences
- Complexity creep is visible in the artifacts: GSD's installer is a single file of about 10,700 lines, AI-DLC advertises 33 stages and a 145-event audit trail, Spec Kit now has extensions, presets, workflows, overlays, bundles and catalogs. Each started simple. A generic harness should set a hard budget (file count and always-loaded line count) and keep optional parts out of the default install.
- The highest-comment user complaints are about interaction cost (too many questions, over-specified plans, token burn), not about missing features. A two-lane design (quick lane with a single plan file, full lane with spec/plan/tasks) is the common remedy.
- Deterministic merges of agent-written Markdown (OpenSpec archive and sync) are a known weak spot; append-only logs and per-unit folders that are moved, not merged, avoid the problem.
- Because agents and their file conventions churn quickly, per-agent adapters should be thin, generated and disposable, with all durable state in one agent-neutral folder.
- Windows needs to be designed in from the start: no symlinks in installed output, PowerShell and POSIX variants (or a single Python or Node script), path handling by library, and no reliance on hooks that assume bash.

### Gaps
- Issue bodies were not read, so the issue titles above are signals of topics raised, not verified descriptions of defects or their resolution.
- No quantitative token-overhead measurements for any kit were found on the fetched pages.
- Independent criticism newer than October 2025 (covering Spec Kit 1.x, OpenSpec 2.x, BMAD v7, GSD Core) was not located; the Böckeler article predates all of them.
- Hacker News, Reddit and Thoughtworks Radar commentary was not searched.

## 6. Licences: which ideas and files can be reused or adapted, and under what terms

### Takeaway
Most of the useful prior art is MIT (Spec Kit, OpenSpec, Superpowers, GSD Core, beads, Agent OS, Ruler, rulesync, Anthropic quickstarts, claude-code-harness) or more permissive still (AI-DLC is MIT-0), so templates and file layouts can be adapted with attribution. The exceptions needing care are Task Master (MIT plus Commons Clause), BMAD (MIT text plus trademark restrictions), the two Apache-2.0 projects (NOTICE and change-marking duties), Lopopolo's CC-BY-4.0 text, and material with no licence at all (the ACE essay, Kiro).

### Cited Findings
- MIT per the API `license.spdx_id` field: github/spec-kit, Fission-AI/OpenSpec, obra/superpowers, open-gsd/gsd-core (and the archived gsd-build/get-shit-done), gastownhall/beads, buildermethods/agent-os, intellectronica/ruler, dyoshikawa/rulesync, anthropics/claude-quickstarts, Chachamaru127/claude-code-harness, agentsmd/agents.md — [GitHub API metadata, see table in section 1](https://docs.github.com/rest/repos/repos#get-a-repository); for example [spec-kit LICENSE](https://github.com/github/spec-kit/blob/main/LICENSE), [OpenSpec LICENSE](https://github.com/Fission-AI/OpenSpec/blob/main/LICENSE), [superpowers LICENSE](https://github.com/obra/superpowers/blob/main/LICENSE), [gsd-core LICENSE](https://github.com/open-gsd/gsd-core/blob/next/LICENSE).
- MIT-0 (no attribution requirement): awslabs/aidlc-workflows — [repo](https://github.com/awslabs/aidlc-workflows), README badge "license-MIT--0" — [README](https://github.com/awslabs/aidlc-workflows/blob/main/README.md).
- Apache-2.0: gemini-cli-extensions/conductor, revfactory/codex-harness (which also carries a `NOTICE` file and states it is "an independent migration of revfactory/harness"), humanlayer/humanlayer, openai/codex — [conductor LICENSE](https://github.com/gemini-cli-extensions/conductor/blob/main/LICENSE), [codex-harness README](https://github.com/revfactory/codex-harness/blob/main/README.md), [codex-harness tree](https://github.com/revfactory/codex-harness/tree/main).
- BMAD: the LICENSE file is MIT text ("Copyright (c) 2025 BMad Code, LLC") followed by a trademark notice: "BMad™, BMad Method™, and BMad Core™ are trademarks of BMad Code, LLC... The use of these trademarks in this software does not grant any rights to use the trademarks for any other purpose", with a separate `TRADEMARK.md`. The API reports NOASSERTION for this reason — [BMAD LICENSE](https://github.com/bmad-code-org/BMAD-METHOD/blob/main/LICENSE).
- Task Master: "MIT License" plus "'Commons Clause' License Condition v1.0": "the License does not grant to you, the right to Sell the Software", where "Sell" includes providing it "to third parties, for a fee or other consideration (including without limitation fees for hosting or consulting/support services related to the Software)". Scope: "All Task Master associated files (including all files in the GitHub repository... and in the npm package)" — [Task Master LICENSE](https://github.com/eyaltoledano/claude-task-master/blob/main/LICENSE).
- lopopolo/harness-engineering: CC-BY-4.0 per the API, with a `COPYING.md` alongside `LICENSE` — [repo](https://github.com/lopopolo/harness-engineering).
- No licence declared (API `license: null`): humanlayer/advanced-context-engineering-for-coding-agents and kirodotdev/Kiro — [ACE repo](https://github.com/humanlayer/advanced-context-engineering-for-coding-agents), [Kiro repo](https://github.com/kirodotdev/Kiro).
- humanlayer/12-factor-agents reports NOASSERTION through the API because it is dual-licensed: content and images CC BY-SA 4.0, code Apache-2.0; the `LICENSE` file is Apache-2.0 text — [README](https://github.com/humanlayer/12-factor-agents/blob/main/README.md), [LICENSE](https://github.com/humanlayer/12-factor-agents/blob/main/LICENSE).
- OpenAI's blog post and cookbook page state no licence on the fetched pages; the cookbook repository as a whole is MIT per the API — [openai/openai-cookbook](https://github.com/openai/openai-cookbook), [cookbook article](https://developers.openai.com/cookbook/articles/codex_exec_plans.md).
- OpenSpec is MIT but its CLI collects anonymous telemetry by default — [OpenSpec README](https://github.com/Fission-AI/OpenSpec/blob/main/README.md).

### Inferences
- Safe to adapt with an MIT notice retained: Spec Kit's task-line format and three-flavour script set, OpenSpec's delta-spec and `schema.yaml` artifact graph, Superpowers' skill structure and bootstrap approach, GSD's `STATE.md` template and `.planning/` naming scheme, Anthropic's `feature_list.json` schema and session protocol, Ruler's backup-and-revert design. Copying substantial text means carrying each project's copyright notice; re-expressing the idea in new wording does not.
- AI-DLC (MIT-0) is the least encumbered source for copying text verbatim.
- Avoid copying files from Task Master if the harness might ever be sold or offered as a paid service; reuse only the general idea of a tagged `tasks.json` with dependencies and a test strategy field. Avoid BMAD names and agent personas (trademark).
- From Apache-2.0 sources (Conductor, codex-harness), copied files must keep notices and state changes; layout ideas such as `conductor/tracks/<id>/{spec.md,plan.md,metadata.json}` and `.codex/agents/*.toml` role sandboxes are not themselves restricted.
- For unlicensed material (ACE essay, Kiro docs) and for the OpenAI blog, reuse concepts only (research/plan/implement with compaction; requirements/design/tasks; steering inclusion modes; AGENTS.md as a map) and cite, without copying text. Lopopolo's repo can be quoted or adapted with attribution under CC-BY-4.0. 12-factor-agents prose is CC BY-SA 4.0, so adapted text would carry a share-alike obligation; restating the ideas avoids that.
- This is a reading of licence files and API fields, not legal advice; idea-versus-expression boundaries should be confirmed by whoever owns the harness's licensing decision.

### Gaps
- LICENSE files were opened only for BMAD and Task Master. For the other repos the licence comes from the GitHub API field, which reflects GitHub's automatic detection.
- Whether individual template files inside these repos carry different headers or third-party content was not checked.
- The terms covering kiro.dev documentation were not read.
- No check was made for patents, contributor licence agreements or trademark policies beyond BMAD's notice.
