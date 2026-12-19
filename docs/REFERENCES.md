# References

Status: design draft, 2026-12-11.

Every external source cited anywhere in this document set, grouped by publisher. All were read as documentation by the research that precedes this set, on or before 2026-12-11, and are taken from the research report and its notes. No new source was fetched while writing these documents, and nothing was executed against any agent. A link here supports a statement about what a page says, not about what a tool does.

Address note: the research records that Codex documentation addresses under `developers.openai.com/codex/` redirect to `learn.chatgpt.com`. Links are given as the research fetched them.

## OpenAI

| Source | Used for |
|---|---|
| [Harness engineering](https://openai.com/index/harness-engineering/) | Short `AGENTS.md` as a map; `docs/` as system of record; `docs/exec-plans/active` and `completed`; linters with remediation messages; central enforcement with local autonomy. |
| [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md) | Instruction chain, `AGENTS.override.md`, 32 KiB cap, project root by `.git`, no reload, the command to check loaded instructions. |
| [Codex hooks](https://learn.chatgpt.com/docs/hooks) | Hook events, `.codex/hooks.json`, exit code 2, `Stop` continuation, per-hash trust and `/hooks`, one format per layer, "not a complete enforcement boundary". |
| [Codex skills](https://learn.chatgpt.com/docs/build-skills) | `.agents/skills` locations, description rules, same-name skills not merged, `/skills`. |
| [Codex config basics](https://learn.chatgpt.com/docs/config-file/config-basic) | Project trust; untrusted projects skip project config, hooks and rules. |
| [Codex advanced config](https://learn.chatgpt.com/docs/config-file/config-advanced) | Inline hook example using `git rev-parse --show-toplevel`; the "some environments" wording on protected paths; telemetry redaction. |
| [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security) | Sandbox and approval defaults; `.git`, `.codex`, `.agents`, `.aws` read-only under `workspace-write`. |
| [Sandboxing](https://learn.chatgpt.com/docs/sandboxing) | Listed for the protected-paths conflict; the research could not confirm the statement on this page. |
| [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) | `codex exec`, its Git repository requirement, `--json` output. |
| [Codex rules](https://learn.chatgpt.com/docs/agent-configuration/rules) | Rules are experimental; reason they are not used. |
| [Codex custom prompts](https://learn.chatgpt.com/docs/custom-prompts) | Custom prompts are deprecated in favour of skills. |
| [Codex best practices](https://learn.chatgpt.com/guides/best-practices) | Keep `AGENTS.md` short; add rules after repeated mistakes; use worktrees for parallel work. |
| [Codex changelog](https://learn.chatgpt.com/docs/changelog) | Latest Codex CLI version on the research date (0.177.1). |
| [Build plugins](https://developers.openai.com/codex/plugins/build) | One side of the plugin hook manifest conflict. |
| [Using PLANS.md for multi-hour problem solving](https://developers.openai.com/cookbook/articles/codex_exec_plans) | Archived cookbook article; the `.agent/PLANS.md` location. |
| [codex_exec_plans.md, raw](https://raw.githubusercontent.com/openai/openai-cookbook/HEAD/articles/codex_exec_plans.md) | ExecPlan section names and rules, quoted in the plan specification. |
| [Run long-horizon tasks with Codex](https://developers.openai.com/blog/run-long-horizon-tasks-with-codex) | The `docs/plans.md` location; third published plan layout. |

## Anthropic

| Source | Used for |
|---|---|
| [Claude Code memory](https://code.claude.com/docs/en/memory) | `CLAUDE.md` ancestor loading, 200-line target, `@AGENTS.md` import, native `AGENTS.md` conditions, symlink warning, comment stripping, `claudeMdExcludes`, `/status`. |
| [Claude Code hooks](https://code.claude.com/docs/en/hooks) | Hook events and settings shape, exit code 2, eight-block cap, exec form with `args`, `${CLAUDE_PROJECT_DIR}`, timeouts, full user permissions, non-interactive trust. |
| [Claude Code skills](https://code.claude.com/docs/en/skills) | `.claude/skills/` locations, personal skill precedence, reserved folder name, commands merged into skills. |
| [Claude Code settings](https://code.claude.com/docs/en/settings) | Strict JSON, precedence, no parent-directory fallback, trust keyed on the repository root, `deny` timing. |
| [Claude Code permissions](https://code.claude.com/docs/en/permissions) | Permission rule forms and evaluation order. |
| [Claude Code best practices](https://code.claude.com/docs/en/best-practices) | "Something it can run that comes back pass or fail"; the enforcement ladder; `/goal`, `/code-review`; retired advice. |
| [Claude Code monitoring](https://code.claude.com/docs/en/monitoring-usage) | Prompt text redacted from telemetry by default. |
| [Effective harnesses for long-running agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents) | Session start-up routine, one feature per session, JSON feature list with one mutable field, clean state, end-to-end testing. |
| [Harness design for long-running application development](https://www.anthropic.com/engineering/harness-design-long-running-apps) | Each component encodes an assumption; self-grading skews positive; cost of a full harness. |
| [Building a C compiler](https://www.anthropic.com/engineering/building-c-compiler) | Terse test output, `ERROR` with the reason on one line, a fast option. |
| [Demystifying evals for AI agents](https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents) | Eval method: tasks from real failures, grade outcomes, multiple trials. |
| [Memory tool](https://platform.claude.com/docs/en/agents-and-tools/tool-use/memory-tool) | "ASSUME INTERRUPTION". |
| [coding_prompt.md, claude-quickstarts](https://raw.githubusercontent.com/anthropics/claude-quickstarts/HEAD/autonomous-coding/prompts/coding_prompt.md) | "YOU CAN ONLY MODIFY ONE FIELD"; the coding-session protocol. |

## Google

| Source | Used for |
|---|---|
| [Transitioning Gemini CLI to Antigravity CLI](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/) | Gemini CLI replaced by Antigravity CLI on 2026-06-18 for most accounts. |
| [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/) | Files Antigravity reads and how far up it walks. |
| [Antigravity rules](https://antigravity.google/docs/rules/) | 24,000-byte rule file limit, always-on budget, `trigger` front matter requirement. |
| [Antigravity skills](https://antigravity.google/docs/skills/) | `.agents/skills/`. |
| [Antigravity hooks](https://antigravity.google/docs/hooks/) | `.agents/hooks.json` and its six events; exit-code semantics not confirmed. |
| [Gemini CLI GEMINI.md](https://geminicli.com/docs/cli/gemini-md/) | `GEMINI.md` default and `context.fileName`. |
| [Gemini CLI configuration](https://geminicli.com/docs/reference/configuration/) | `context.memoryBoundaryMarkers`; one side of the folder-trust conflict. |
| [Gemini CLI skills](https://geminicli.com/docs/cli/skills/) | `.agents/skills/` preferred over `.gemini/skills/`. |
| [Gemini CLI hooks reference](https://geminicli.com/docs/hooks/reference/) | Eleven events, `AfterAgent`, timeouts in milliseconds. |
| [Gemini CLI trusted folders](https://geminicli.com/docs/cli/trusted-folders/) | Folder trust; "Trust parent folder" trusts all subdirectories. |

## Standards bodies and specifications

| Source | Used for |
|---|---|
| [agents.md](https://agents.md/) | The `AGENTS.md` open format; suggested sections; one side of the `context.fileName` conflict. |
| [Agent Skills specification](https://agentskills.io/specification) | `SKILL.md` format: `name`, `description`, size guidance. |
| [Adding skills support](https://agentskills.io/client-implementation/adding-skills-support.md) | Quoting descriptions that contain colons. |
| [Semantic Versioning](https://semver.org/) | Versioning; the need for a declared public API. |
| [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/) | Changelog format. |
| [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/) | Commit subject grammar. |
| [MADR](https://adr.github.io/madr/) | Decision record path, sections and front matter. |
| [JSON Schema specification](https://json-schema.org/specification) | Draft 2020-12 for all schemas. |
| [gitattributes](https://git-scm.com/docs/gitattributes) | Line-ending attributes and defaults on Windows. |
| [OWASP Agentic Skills Top 10](https://owasp.org/www-project-agentic-skills-top-10/) | Existence of a skill-risk list; individual risk names not confirmed. |

## GitHub prior art

Licences are as recorded in the research report, which read the GitHub licence field for most projects and opened the LICENSE file only for two (see cautions below).

| Source | Licence | Used for |
|---|---|---|
| [Spec Kit upgrade guide](https://github.com/github/spec-kit/blob/main/docs/upgrade.md) | MIT | Hash manifest; upgrade stops on locally modified files. |
| [Spec Kit manifest.py](https://github.com/github/spec-kit/blob/main/src/specify_cli/integrations/manifest.py) | MIT | Manifest fields; refusal of absolute paths, `..` and symlinks. |
| [Spec Kit existing projects](https://github.com/github/spec-kit/blob/main/docs/how-to/existing-projects.md) | MIT | "Do not invent standards merely to fill the constitution template". |
| [OpenSpec](https://github.com/Fission-AI/OpenSpec) | MIT | Prior art; collects anonymous telemetry by default, which this design does not. |
| [OpenSpec existing projects](https://github.com/Fission-AI/OpenSpec/blob/main/docs/existing-projects.md) | MIT | "You write specs only for what you're about to change". |
| [Superpowers porting guide](https://github.com/obra/superpowers/blob/main/docs/porting-to-a-new-harness.md) | MIT | Skills name actions, never tools; neutral core plus thin bootstrap. |
| [Superpowers verification skill](https://github.com/obra/superpowers/blob/main/skills/verification-before-completion/SKILL.md) | MIT | "Evidence before claims, always". |
| [GSD Core architecture](https://github.com/open-gsd/gsd-core/blob/next/docs/ARCHITECTURE.md) | MIT | File manifest for clean uninstall. |
| [GSD Core install guide](https://github.com/open-gsd/gsd-core/blob/next/docs/how-to/install-on-your-runtime.md) | MIT | Windows shim breakage after a Node.js upgrade. |
| [GSD state template](https://raw.githubusercontent.com/gsd-build/get-shit-done/HEAD/get-shit-done/templates/state.md) | MIT recorded for the successor repository, GSD Core; this archived repository was not checked | Current-state file under 100 lines; "a DIGEST, not an archive". |
| [GSD continue-here template](https://raw.githubusercontent.com/gsd-build/get-shit-done/HEAD/get-shit-done/templates/continue-here.md) | Same | Hand-off note deleted after resume. |
| [beads events journal](https://raw.githubusercontent.com/steveyegge/beads/HEAD/docs/reference/events-journal.md) | MIT | Shape of an ordered event record; a 7-day retention figure for a different system. Ideas only. |
| [AI-DLC workflows](https://github.com/awslabs/aidlc-workflows) | MIT-0 | `doctor`, `update`, `rollback`, `uninstall`; backups kept inside a tool folder as a cautionary case. |
| [Conductor new-track skill](https://raw.githubusercontent.com/gemini-cli-extensions/conductor/HEAD/skills/conductor-new-track/SKILL.md) | Apache-2.0 | Index-first reading of project documents. |
| [codex-harness README](https://github.com/revfactory/codex-harness/blob/main/README.md) | Apache-2.0 | Dry-run install and separate validation; uses `.harness/runs/` and a `harness` skill name (collision note). |
| [claude-code-harness README](https://github.com/Chachamaru127/claude-code-harness/blob/main/README.md) | MIT | "The assistant must not rewrite protected settings to pass its own check"; uses `harness-` skill names (collision note). |
| [coding_prompt.md, claude-quickstarts](https://raw.githubusercontent.com/anthropics/claude-quickstarts/HEAD/autonomous-coding/prompts/coding_prompt.md) | MIT | Listed under Anthropic above. |

Other prior art named in the research report and considered in the design, without a direct citation in this set: Spec Kit as a whole, GSD Core, beads, Conductor, ruler, Task Master, BMAD, the harness-engineering field guide, the advanced-context-engineering essay, Kiro and 12-factor-agents. Their licences matter for the cautions below; their links are in the research report.

## Research papers

| Source | Used for |
|---|---|
| [arXiv 2602.11988](https://arxiv.org/abs/2602.11988) | Controlled study: context files did not generally raise task success and raised cost. Figures differ between versions and were flagged as internally inconsistent; quote direction only (`OPEN-QUESTIONS.md` Q17). |
| [arXiv 2601.20404](https://arxiv.org/abs/2601.20404) | Study reporting lower runtime and output tokens with `AGENTS.md`. Not reconciled with the paper above. |

## Other

| Source | Kind | Used for |
|---|---|---|
| [ARCHITECTURE.md essay](https://matklad.github.io/2021/02/06/ARCHITECTURE.md.html) | Individual blog | Keep architecture documents short and stable; name code instead of linking it; revisit rarely. |
| [Diátaxis](https://diataxis.fr/) | Documentation framework | The four document types `tutorial`, `how-to`, `reference`, `explanation`. |
| [Ansible blockinfile](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/blockinfile_module.html) | Tool documentation | Marker-delimited managed blocks. |
| [Writing a good CLAUDE.md](https://www.humanlayer.dev/blog/writing-a-good-claude-md) | Vendor blog, secondary | Instruction-count estimate; not used as the basis for any limit. |
| [Context rot](https://www.trychroma.com/research/context-rot) | Vendor research, secondary | Recall falls as context grows; not used as the basis for any limit. |

## Licence cautions

This section repeats the research report's reading of licence files and licence fields. It is not legal advice, and the harness's own licence is undecided (`OPEN-QUESTIONS.md` Q16).

1. **Default rule for the build: copy no text.** Every template, skill, block and document shipped in the package is to be written from scratch. Ideas, structures and field names may be reused; wording may not, unless the rule for that source below is followed. If this rule holds, no third-party notice is owed.
2. **MIT sources** (Spec Kit, OpenSpec, Superpowers, GSD Core and the archived GSD repository, beads, claude-quickstarts, ruler, claude-code-harness): text may be adapted if the copyright and permission notice is kept with it. The research took these licences from the GitHub licence field and did not open the LICENSE files.
3. **MIT-0** (AI-DLC workflows): recorded as the least encumbered source for verbatim reuse; no attribution is required by that licence.
4. **Apache-2.0** (Conductor, codex-harness): copied files must keep their notices, and changes must be marked.
5. **CC-BY-4.0** (the harness-engineering field guide): quoting or adapting requires attribution.
6. **CC BY-SA 4.0** (12-factor-agents prose): adapted prose would have to carry the same licence. Use concepts only.
7. **MIT with Commons Clause** (Task Master): the clause withholds the right to sell the software, defined to include hosting and consulting fees. Use ideas only, in case the harness is ever sold or used in paid work. The research opened this LICENSE file.
8. **MIT text plus a trademark notice** (BMAD): avoid its names and personas. The research opened this LICENSE file.
9. **No licence declared** (the advanced-context-engineering essay, Kiro's repository, OpenAI's blog posts and documentation, Anthropic's and Google's documentation and posts): reuse concepts only, with citation. The short quotations in this document set are quotations for reference, each with its link.
10. **The ExecPlan section names** come from an OpenAI cookbook article. The research does not record that repository's licence. The harness uses the section names as headings; the template text under them is to be written from scratch, and the licence is to be checked before any wording is copied.
11. **Names.** Do not use another project's product names, skill names or persona names. This is also why the harness uses the `hx-` prefix instead of `harness-`.
12. **Standards** (Agent Skills, `AGENTS.md`, SemVer, Keep a Changelog, Conventional Commits, MADR, JSON Schema): the harness implements formats; it does not redistribute their text.
