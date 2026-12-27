# Harness design documents

**What is built: Harness 1.9.0.** Start with these:

| File | Contents |
|---|---|
| `LEAN-DESIGN.md` | The harness as built: layout, what each script does, what was tested for each version, known limits |
| `harness-diagram.html` | One picture of it (open it in a browser): the main harness, the projects, one session, team mode and the 1.7.0 parts |
| `install-guide.html` | Step-by-step installation (open it in a browser): four situations; PowerShell, Git Bash, WSL, macOS and Linux; copy buttons |
| `../README.md`, `../INSTALL.md` | What it does and how to install, upgrade and use it |
| `specs/`, `plans/` | The design and build plan of team mode (1.4.0) |

In 1.9.0: reuse before writing, the Rule of 2-3, dead-code rules in the roles, and an optional hygiene report
(`HYGIENE_CMD`; `INSTALL.md`, "Upgrade to 1.9.0").

In 1.8.2: crash recovery (whole-file state writes, a RECOVERY briefing, `doctor.sh --recover`; `INSTALL.md`, "Upgrade to 1.8.2").

In 1.8.0:

- **Global checks:** a check you approve for every project (`learn.sh check approve --global`) reaches the others
  with `sync-all`; it costs no AI tokens (`INSTALL.md`, "Upgrade to 1.8.1").
- **`sync-all`:** sync, then upgrade every idle project; busy ones are only read.
- **Proposals at close:** `batch.sh close` prints the checks that wait for your Global, Project or Dismiss.
- **The integration branch is kept** while unfinished work started from it (`close --pr`, `batch.sh cleanup`).

In 1.7.0:

- **Team mode** builds several features at once, each in its own git worktree, and checks the whole pull
  request once before your branch moves (`INSTALL.md`, section W).
- **Serial lanes:** commands that share a database or port queue through `feature.sh serial`;
  `SERIAL_RESOURCES="e2e-lane:3"` allows three at once, each with its own `HX_LANE`.
- **Pre-review gate:** `feature.sh ready` runs the static and approved checks before any reviewer starts
  (`PRE_REVIEW`, `PRE_REVIEW_COMMAND`).
- **`QUICK_TEST_COMMAND`:** fast tests for `feature.sh check`; `done` and `close --pr` run the full
  `TEST_COMMAND`.
- **`score.sh --time`:** where the time went, with the waits kept apart.
- **WSL route on Windows:** a project's harness scripts run in WSL when they can; its own commands stay in
  Git Bash (`RUN_IN_WSL="no"` or `HX_WSL=0` turns it off).
- **`install-main`:** sets up or upgrades a standalone Main Orchestrator with an empty memory of its own
  (`INSTALL.md`, section Y).

# The earlier, larger design (not built)

**Status: design draft, 2026-12-11.** Nothing described from here on has been built. No command in these documents has been executed, and no statement about an AI coding agent's behaviour has been tested against that agent; such statements are claims from the tools' documentation as read on that date.

> **Read `LEAN-DESIGN.md` first.** It describes the harness that was actually built (version 1.9.0, in the folder above this one): a small, shell-only, AGENTS.md-first design. Everything below this note describes an earlier, larger design that was **not** built and is kept only as background.

## What this is

The design of a "harness": a small, installable set of files that guides and checks AI coding agents working in a software project. It consists of a short instruction block, six skills, one command-line program, plain-file state (features, plans, progress, events), and a verify command. An AI agent installs it into a project by following the procedures in `sops/`, with a human approving every plan and doing every trust step.

It installs into three situations: an existing working project, an empty folder, and each project under a parent folder that holds several.

## Assumption: Codex first, with adapters

The primary target is **OpenAI Codex**. The core is tool-neutral: a root `AGENTS.md` and Agent Skills in `.agents/skills/`, which Codex and Google's Antigravity CLI read in place. **Claude Code** is supported through a thin adapter (a `CLAUDE.md` that imports `AGENTS.md`, plus copies of the skills). The **legacy Gemini CLI** is supported by one optional settings key. Hooks are optional and exist for Codex and Claude Code only.

Main decisions, all recommended and awaiting the user's confirmation (`ARCHITECTURE.md` section 12):

- Runtime: Node.js with built-in modules only; every command is `node .harness/bin/harness.mjs <command>`.
- Harness directory: `.harness/` in the project root; skills prefixed `hx-`.
- The harness works without hooks. Hooks are an opt-in component.
- The installer plans, shows the plan, and writes only after a human approves; everything it writes is recorded in a manifest with SHA-256 hashes.

## Files

| File | Contents |
|---|---|
| `README.md` | This index. |
| `ARCHITECTURE.md` | Goals, principles, component model, directory layouts, per-tool discovery, session lifecycle, install scenarios and isolation, security and trust, decision log. |
| `SPECIFICATION.md` | Normative rules: every installed path, managed blocks, skills, hooks, profile, CLI commands, verify contract, state file formats with examples, manifest, versioning, acceptance criteria. |
| `schemas/` | Twelve JSON Schema (draft 2020-12) files, one per machine-readable file; they validate the examples in `SPECIFICATION.md`. |
| `CONVENTIONS.md` | Working rules for agents and humans: instruction files, docs and index, plans and progress, commits, definition of done, protected state, naming, project extensions. |
| `VERIFICATION.md` | The five verification layers, evidence rules, doctor checks, completion gates per tool, loop guards, brownfield baseline, how to evaluate the harness. |
| `sops/SOP-00-preflight.md` | Read-only checks and human decisions before any install. |
| `sops/SOP-01-install-existing-project.md` | Install into a working project. |
| `sops/SOP-02-install-empty-folder.md` | Install into an empty folder. |
| `sops/SOP-03-install-multi-project-parent.md` | Install one independent harness per project under a parent folder. |
| `sops/SOP-04-upgrade.md` | Upgrade an installed harness. |
| `sops/SOP-05-uninstall-and-rollback.md` | Remove the harness, or undo an install or upgrade. |
| `sops/SOP-06-post-install-verification.md` | Checks after install, including the human-only trust and hook steps. |
| `REFERENCES.md` | Every source cited, by publisher, with licence cautions. |
| `OPEN-QUESTIONS.md` | What is not known: open questions, executed tests that would settle them, decisions with no source, source conflicts. |

Schemas in `schemas/`: `manifest`, `registry`, `features`, `baseline`, `docs-index`, `profile`, `event`, `verify-summary`, `workspace`, `doc-frontmatter`, `plan-frontmatter`, `progress-current` (each `<name>.schema.json`).

## Reading order

1. `README.md` (this file).
2. `ARCHITECTURE.md`: read fully. It gives the shape and the reasons.
3. `SPECIFICATION.md`: sections 1 to 3 first (terms, runtime, layout), then the rest as reference.
4. `OPEN-QUESTIONS.md`: section 1 (the recommended first milestone) and section 4 (decisions with no source), before planning any build.
5. `VERIFICATION.md` and `CONVENTIONS.md`.
6. `sops/` in number order.
7. `REFERENCES.md` when a source is needed.

`ARCHITECTURE.md` and `SPECIFICATION.md` are the source of truth for names, paths and formats. If another file disagrees with them, the other file is wrong.

## How to read the labels

Every document separates three kinds of statement:

- **(S)** a sourced claim, followed by a link. It says what a page states.
- **(D)** a design decision made in these documents. No vendor documents it.
- `UNVERIFIED` a point the research could not confirm. It is carried through, never smoothed over, and is tied to an open question (`Q1` to `Q18`) or an executed test (`T1` to `T12`) in `OPEN-QUESTIONS.md`.

In `SPECIFICATION.md`, MUST, SHOULD and MAY are requirement levels.

## Scope limits

These documents are a design. They do not contain the harness, installer code or a build plan. Version 1 leaves out, on purpose: monorepo mode, plugin packaging, MCP and subagent configuration, Git hook and CI installation, hooks for Google's tools, and telemetry (`ARCHITECTURE.md` section 13).

## Where the design came from

A research report and six sets of research notes, dated 2026-12-11, covering OpenAI, Anthropic and Google documentation, open standards, installation practice, state and verification practice, and prior-art projects. Every external fact in these documents comes from that material. No new research was done while writing them.
