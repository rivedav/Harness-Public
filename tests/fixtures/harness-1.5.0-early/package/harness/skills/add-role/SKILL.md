---
name: add-role
description: Adds a new agent (a role, a sub-agent) with one specific job to this project's harness, for example a tester, security reviewer, UI checker or database migration checker, optionally with a skill that holds the job's know-how. Use whenever the user asks to add, create or define an agent, sub-agent, role, specialist or reviewer for this project, even if they only describe the job ("I want something that checks accessibility on every UI change").
---

# Add a role (an agent with a specific job)

A role is a plain file the leader hands work to, so every AI can follow it. The script
`harness/bin/role.sh add` writes all the fixed parts in one step and refuses bad input; you
only agree the job with the user and write the steps. `doctor.sh` checks the result.

## 0. Before you start

Look at the boot briefing. If it shows **UPGRADE AVAILABLE**, tell the user the role works now,
but the newest checks come with the upgrade (ask in the main harness after this session).

Check `harness/roles/index.md` first: `db-reviewer` (schema and migrations), `test-reviewer` (test
quality) and `sanity-checker` (release check) are already there. Suggest a new role only for a job
none of them does.

## 1. Agree the job with the user: a wizard

Ask like a Windows setup wizard: one multiple-choice question at a time in the tool's question
dialog (Claude Code: `AskUserQuestion`; otherwise a numbered list), plain words, 2 to 4
choices, the recommended one first and marked "(Recommended)", one line each on what it does,
and Cancel where it makes sense. The user only picks; work out the technical values yourself.
If the user already described the job, skip screen A and fill it in from what they said.

| Screen | Ask | Choices (recommended first) | Sets |
|---|---|---|---|
| A · Job | "What should the new helper check?" Suggest from the project (payments or login: security; screens: accessibility; migrations: database changes) | 3 suggestions / the user types their own in "Other" | the job |
| B · Proposal | Show in plain words: its name (not one of the core roles: leader, implementer, reviewer, arbiter, scout, documenter), what it checks, what it never does, when it runs | Looks right (Recommended) / Change what it checks / Change when it runs / Cancel | **name** (lowercase-with-hyphens), **description** (one line, at least 40 characters: what it does, what it never does, when to use it; no ": " or " #"; tools choose sub-agents by this text), **trigger** |
| C · How often | "Run it only for features that match, or for every feature?" | Only matching features (Recommended) / Every feature | `--always` for every feature |
| D · Cost | "Which model should it use?" (In team mode the leader runs it at least at the reviewer's model rung: `feature.sh model <id> <name>`.) | Fast and cheap, haiku (Recommended for a checker) / Same as this session / Strongest, opus, for hard judgement | `--model` |
| E · Create | One-line summary. "Create it now?" | Create it (Recommended) / Back / Cancel | runs steps 2 to 4 below |
| F · Save | "Save the new helper in git?" | Save on this computer (Recommended) / New branch and pull request / I'll do it myself / Undo it | commit only the files the script listed |
| G · Finish | What it does from now on, in one or two lines | Done / Add another helper | back to screen A |

Defaults without asking: **read-only** (it reports and never changes code; `--writes-code` only
if the user asks for a helper that writes code: rare, only the implementer normally does); it is
registered as a Claude Code sub-agent automatically (`--no-subagent` only if the user asks);
a **skill** (checklist) is created when the job needs its own standard, after checking
`harness/skills/index.md` for one that fits. Do not invent business rules: ask on screen B.

## 2. Run the script

    bash harness/bin/role.sh add <name> "<description>" "<trigger>" [--skill <skill>] [--writes-code] [--no-subagent] [--always] [--model M]

(Windows without Git Bash: `harness\hx.cmd role add ...`.) It writes `harness/roles/<name>.md`
from the template (name, description, trigger, may / may not, report file
`harness/progress/<name>_<id>.md`, hand-back), the row in `roles/index.md`, with `--skill` a
skill skeleton and its row in `skills/index.md` (an existing skill is reused, not overwritten),
and `.claude/agents/<name>.md` with the same name and description. If it refuses, fix what it
says and run it again.

## 3. Fill in the TODO lines

- In the role file: Purpose, Receives, and the Steps (what to check, in order, each finding with
  file:line). Keep the generated first and last steps.
- Optional, when changed files decide the trigger: add a line `paths: "*/auth/* *.sql"` to the front
  matter. The role is then required for every feature that changed a matching file. How matching
  works: `harness/roles/index.md`, "When an added role is required".
- In a new skill: the description and the checklist. Short and specific beats long; link to
  `harness/docs/` instead of copying. To write or improve a skill's text in Claude Code, the
  `skill-creator` skill helps. If the tool has its own skill for this job (Claude Code:
  `security-review`, a design or testing skill), you may add a step "If your tool offers the
  `<x>` skill, use it as well"; the harness skill stays the source every AI can read.
- Precedence if two skills disagree: the project's `AGENTS.md` rules and
  `harness/docs/verification.md` and `conventions.md` win over any skill; a project skill wins
  over a global one. Do not write a skill that weakens tests, review or security rules.

## 4. Check and report

1. Run `bash harness/bin/doctor.sh` (Windows: `harness\hx.cmd doctor`) and fix every warning
   about the new role, skill or sub-agent until none is left.
2. Tell the user in plain words what was created and when it runs, then go to screen F. From now on `feature.sh done` refuses a feature for which the leader named this
   role (`feature.sh roles <id> <name>`), or every feature if it is `--always`, until its latest
   report says `Verdict: PASS`.
