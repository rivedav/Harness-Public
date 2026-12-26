---
name: harness
description: The harness main menu - a Windows-setup-style wizard where the user only picks choices. Use when the user types /harness, "menu", "install", "start", "help", "what can you do", or asks for any harness task without enough detail (install, upgrade, remove, set up or upgrade a Main Orchestrator, add a helper agent, turn on team mode, check projects, share lessons, skills or requirements).
---

# Harness main menu (a wizard: the user only picks)

Every question is a multiple-choice screen in the tool's question dialog (Claude Code:
`AskUserQuestion`; a tool without one: a numbered list, "type the number"). Rules for every
screen:

- A header of a few words, for example "Menu", "Install 2 of 6".
- One plain sentence: what this screen decides. No commands, flags or file names unless asked.
- 2 to 4 choices (the tool's limit), the recommended one first and marked "(Recommended)", each
  with one line on what it does. "Other" (typed) is always available from the tool; never require it
  except for a new name, a lesson's text or a requirement's text.
- Back to the previous screen and Cancel where they fit. Nothing changes before the screen that
  says "Install", "Create", "Apply" or "Save".
- A problem never ends the wizard: turn it into the next screen's choices (poka-yoke).
- Do the work between screens yourself; show only its result in one or two lines.
- When a path ends: a last screen "What next?" with Back to the main menu (Recommended) / Done.

Run the commands as the main harness `AGENTS.md` says (`bash bin/<name>.sh` from Git Bash).

## Picking a folder (used by many paths below)

Never ask the user to type a path when you can offer it. Build the choices from
`brain/registry.tsv` (projects that have the harness) and `bash bin/scan.sh <parent>` on the
folder that holds the main harness and on folders already in the registry (projects that do not
have it yet, empty folders, folders of projects). Offer the most likely 3, the right kind for the
path (a project without the harness to install; a registered one to upgrade or add a helper), and
"Other: type or paste the folder path". If there are more than 3, add "Show more".
For a new project, offer "Create a new folder for me": ask its name (typed), create it next to the
other projects, then continue.

## Main menu: "What do you want to do?"

| Choice | Goes to |
|---|---|
| Install or upgrade the harness, or set up a Main Orchestrator (Recommended when a project has no harness yet) | Menu 1 |
| Helper agents (sub-agents) | Menu 2 |
| My projects: status, reports, start work | Menu 3 |
| Share between projects: lessons, rules, skills, helpers | Menu 4 |

## Menu 1 · Install or upgrade

"What do you want to install?"

| Choice | Then |
|---|---|
| One project, with code or new (Recommended) | Pick the folder, or create a new one, then the install wizard in `AGENTS.md` (screens 1 to 6). Look yourself whether it is empty: an empty folder gets `--git-init`. Never ask |
| Every project in a folder | Pick the folder, then the install wizard with `scan` and `install-all` |
| Set up or upgrade a Main Orchestrator | Menu 1c |
| Upgrade or remove the harness in a project | Menu 1b |

Menu 1b, "Upgrade or remove?": Upgrade a project (Recommended) / Upgrade every project /
Remove the harness from a project. Then pick the project(s), show the dry-run plan in plain
words, a confirm screen (Upgrade / Remove, Back, Cancel), run with `--yes`, and the Save screen
from the install wizard. When upgrading a project without the guardrails, the confirm screen also
offers "This is a multi-tenant SaaS app: add the security guardrails" (`--profile saas-multitenant`;
show the new plan before applying). If the plan's notes ask to refresh the registered helpers, do it
before the Save screen (`HX_NO_HEARTBEAT=1 bash <P>/harness/bin/role.sh subagent --all`). An upgrade
keeps the project's own number of features at once and its reviews per feature (the final check and the
lighter reviews are screen T5b of team mode). A project on 1.5.0 shows the upgrade notice: run the
upgrade before T5b. Removing says first that lessons are kept in `brain/archive/`.

### Menu 1c · Set up or upgrade a Main Orchestrator

A Main Orchestrator is a folder like this one: the menu, the scripts, the package to install and a
memory of its own. Use it for another computer's shared folder, another team or a separate group of
projects. One is enough for all the projects of one person, so say that when this one already serves
the folder. Screens, one at a time; the work between them is `install-main`:

| Screen | Ask | Choices (recommended first) | Then you run |
|---|---|---|---|
| O1 · Folder | "Where should the Main Orchestrator live? It needs a folder of its own, **next to** the projects and not around them. Example: `C:\Apps\Harness` beside `C:\Apps\ProjectA`." | Build the choices: a new folder `Harness` inside the folder that holds the projects (Recommended) / an existing Main Orchestrator to upgrade / Other: paste the folder path / Cancel | `install-main <T> --dry-run` |
| O2 · Contains projects (only if the dry run says the folder directly contains projects) | "`<T>` holds projects (<names>). If the Main Orchestrator goes right there, Claude Code loads its instructions into every one of those projects." | Give it its own folder: `<T>\Harness` (Recommended) / Put it in `<T>` anyway: its instructions then load in every project below / Pick another folder / Cancel | `install-main <T>/Harness --dry-run`, or, only after the second choice, `install-main <T> --allow-projects --dry-run` |
| O2b · Other refusal | Say why in plain words: it is a project, it has files with the same names, it already has a Main Orchestrator, or that one is newer | The folder the message recommends (Recommended; the existing one when there is one) / Pick another folder / Cancel | The dry run again |
| O3 · Plan | The plan in 3 to 5 lines. New: what is copied, and that its memory starts empty (no projects, no lessons from here). Upgrade: old and new version, that its memory is not touched, that each replaced file is kept in `.upgrade-backup`, and the files listed under "Kept" | Set it up, or Upgrade it (Recommended) / Back / Cancel | `install-main <T> --yes` (with `--allow-projects` only if chosen on O2) |
| O4 · Own changes (only after an upgrade that replaced files) | Compare the new `.upgrade-backup` folder with the new files. Only if you find changes that were the user's own, such as an added row in `package/harness/roles/index.md`: "You had changed these: <list>. Put your changes back?" | Put them back (Recommended) / Leave the new files as they are | Edit those files in `<T>` |
| O5 · Save | "Save it in git?" | Save on this computer, nothing sent to GitHub (Recommended) / I'll do it myself / Not now | `git -C <T> init` when it is not a repository, then commit only the core files and `brain/` |
| O6 · Finish | Show, word for word: open Terminal, `cd "<T as a Windows path>"`, `claude`, then type `/harness`. Projects installed from here stay with this one until they are installed from the new one | Back to the main menu (Recommended) / Done | Nothing |

## Menu 2 · Helper agents

Pick the project first (registered projects only). Then "What do you want to do with helpers?"

| Choice | Then |
|---|---|
| Add a new helper | The add-helper wizard, screens A to G in `<P>/harness/skills/add-role/SKILL.md` |
| See the helpers this project has | List each helper with what it does and when it runs, in plain words |
| Set up the standard helpers | `HX_NO_HEARTBEAT=1 bash <P>/harness/bin/role.sh subagent --all`, `doctor.sh`, then the Save screen |
| Team mode: several helpers build at once | The team mode screens below |

Before adding, run `install <P> --dry-run`; if it plans changes, offer "Upgrade first
(Recommended)" / "Add it without upgrading".

**Team mode** (several features built at once, each by its own helpers; the project's own
`harness/roles/leader.md`, "Team mode", says how it runs). New installs have it on, with 5 features
at once; these screens turn it on in an older project, or tune it. Screens, one at a time:

| Screen | Ask | Choices (recommended first) | Sets |
|---|---|---|---|
| T1 · Version | Only if `install <P> --dry-run` plans changes: "Team mode works best with harness 1.8.2. Upgrade this project first?" | Upgrade first (Recommended) / Cancel | the upgrade path of Menu 1b, then back here |
| T2 · How many | "How many features may be built at the same time?" | 5 (Recommended) / 2 or 3 (a small or busy computer) / One at a time: turn team mode off / Back | `PARALLEL`; off is `PARALLEL=1`, then skip to T7 |
| T3 · Tests | "Can several test runs go at the same time?" Look first: a test command that uses a shared database, fixed ports or one browser cannot | 3 at a time (Recommended when the tests share nothing) / One at a time (Recommended otherwise, or when unsure) / Back | `TESTS_AT_ONCE=3` or `1` |
| T4 · Decisions | "Who decides technical questions while it works?" | The stronger AI (arbiter) decides; I am asked only about security, data, money, compliance, permissions, business rules or anything irreversible (Recommended) / Ask me every question | `DECIDE=advisor` or `user` |
| T5 · Shared | "These files must never be changed by two features at once: <what you found: lockfiles, migration or generated folders>. And these things can be used by only one feature at a time, the others wait their turn: <a test database, an end-to-end lane>. Use them?" | Use these (Recommended) / Add more (Other) / None | `SHARED_FILES` (files and folders), `SERIAL_RESOURCES` (names of things used one at a time, such as `test-db e2e-lane`), and `HIGH_RISK` from the project's own rules (login, permissions, tenant isolation, money), keeping what is already set. An older project's `SHARED` is still read: move its entries to the two new settings and set `SHARED=""`. Write every folder with a trailing `/` (`supabase/migrations/`): without it only a file of that name matches; `doctor.sh` reports the slip |
| T5b · Reviews | Only if `REVIEW_GRANULARITY` in `<P>/harness/config.sh` is not `final_check` (or the line is missing): "How should finished features be checked? Risky features are always checked one by one, with a security check. The others no longer get a security check of their own, so the list of sensitive folders must be complete: <`HIGH_RISK` from T5>." | Final check (Recommended when HIGH_RISK is complete): finished features wait on a separate branch; before a pull request one reviewer checks every requirement against the code, and your branch moves only when all of it shipped / Combined reviews: one reviewer checks the features of a batch together before each is merged / Every feature on its own: keep the current reviews / Back | Final check: `SECURITY_REVIEW_MODE="high_risk_or_pr"`, `REVIEW_GRANULARITY="final_check"`, `DOC_PASS_MODE="per_pr"`. Combined: the same with `REVIEW_GRANULARITY="risk_based"`. On its own: nothing. Only between batches (no batch open in `batch.sh`). If the project has no `security-reviewer` role, say that risky features then get no security check, and offer the add-helper wizard after T9 |
| T6 · Setup | Only if new copies need packages: "Each feature works in its own copy of the project. Install packages there with `<command>`?" | Yes (Recommended) / No | `WORKTREE_SETUP` |
| T7 · Apply | One-line summary. "Turn on team mode now?" (or "Save these settings?") | Turn it on (Recommended) / Back / Cancel | appends the settings to `<P>/harness/config.sh` (a line that is already there is changed, not repeated); `HX_NO_HEARTBEAT=1 bash <P>/harness/bin/role.sh subagent --all`; `doctor.sh` until clean |
| T8 · Save | The Save screen from the install wizard (commit `harness/config.sh` and `.claude/agents/`) | as there | |
| T9 · Finish | Show, word for word: open the project (`cd "<path>"`, `claude`) and paste `Run the next batch in team mode.` Say that a feature already in progress finishes first | Done / Back to the main menu | |

## Menu 3 · My projects

"What do you want to know or do?"

| Choice | Then |
|---|---|
| What is waiting on me? (Recommended) | `status --json`; list the open questions per project in plain words; offer "Answer one now" (tells them which project window to open and the sentence to paste) / Back |
| What was done? | Screen: Yesterday / Today / Last 7 days / Pick dates. Runs `report`. Report only what it prints |
| Are my projects getting better? | `scorecard` (Screen: last 3 months / 6 months / 12 months). Report only what it prints |
| Start working on a project | Pick the project. Show, word for word: open Terminal, `cd "<path>"`, `claude`, and the sentence to paste: the Kickoff sentence if `harness/docs/architecture.md` is still the template, otherwise `Start the next pending feature.` |

The project list (`brain/INDEX.md`) is offered as "Other" here or when asked.

## Menu 4 · Share between projects

"What do you want to share?"

| Choice | Then |
|---|---|
| Share lessons now (Recommended) | `sync --dry-run`, say in plain words what would move, confirm screen, `sync` |
| Share and upgrade every idle project | `sync-all`, say in plain words what would be upgraded, which checks would go to every project and which projects are busy and why; confirm screen; `sync-all --yes`; then the Save screen for the projects it names |
| Teach every project something | Screen: A rule or lesson (`learn "<text>"`, then `sync`) / A requirement every new app should consider (screen for its kind: security / data / operations / other, then `catalog add --tag <kind> "<text>"`, then `sync`). The text is typed in "Other" |
| Give a helper or skill to every project | Pick a helper or skill from a registered project (list them), copy it into `package/harness/roles/` or `package/harness/skills/` with its index rows (INSTALL.md K3) or into `brain/skills/<name>/` for a skill, then the "Upgrade every project" path of Menu 1b |
| Clean up | Screen: Shared lessons (the curate flow: `curate`, write proposals, `curate plan`, show them as choices "Apply all (Recommended)" / "Let me pick" / Cancel, `curate apply --yes`, `sync`) / Show all skills (`skills`) |

The harness copies no code between projects. If the user asks to reuse a code module, offer:
"Add it as a requirement for new apps" / "Add it as a feature in another project" (opens Menu 3,
Start working, with the sentence `Add a feature: port <module> from <project>, with tests.`).
