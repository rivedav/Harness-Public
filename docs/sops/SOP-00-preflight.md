# SOP-00: Preflight

Status: design draft, 2026-12-11. The harness is not built. Every `node ... harness.mjs` command below is the **intended interface** defined in `SPECIFICATION.md` section 10; none has been executed.

Conventions used in all SOPs:

- `<package>` is the path of the harness package root. `<project>` is the project root being installed into. `<parent>` is a folder that holds several projects.
- "Agent" is the AI coding agent carrying out the SOP. "Human" is the person who owns the project.
- A step marked **HUMAN** is done or decided by the human only. The agent stops and waits.
- Shell examples are given once when PowerShell and POSIX shells accept the same line, and twice when they differ. No example uses `&&`, so Windows PowerShell 5.1 and PowerShell 7 both work.
- Git and shell commands other than the harness CLI are ordinary usage written from general knowledge. The research did not fetch a source for them; treat them as `UNVERIFIED` until the install test matrix has run (`OPEN-QUESTIONS.md` T2, T9).
- Labels: **(S)** sourced documentation claim, not executed; **(D)** design decision.

## Purpose

Find out, without changing anything, whether the harness can be installed into a target, which install procedure applies, and what the human must decide first.

## Scope

Covers every install. It is the first part of SOP-01, SOP-02 and SOP-03 and is re-run at the start of SOP-04. It writes nothing: not in the target, not in the package, not in any user-level folder.

## Preconditions

1. The package folder is present on the same machine as the target.
2. The agent can read the target folder and all of its ancestor folders.
3. The human is available to answer the questions in "Inputs".

## Inputs

Collected from the human during step 7 and carried into the install SOP:

| Input | Values | Default |
|---|---|---|
| Target path | A folder | none; must be given |
| Tools to support (`--adapters`) | `codex`, `claude`, `antigravity`, `gemini-legacy` | `codex` |
| Hooks (`--components`) | `hooks-codex`, `hooks-claude`, or none | none |
| Project commands to confirm (`--confirm-commands`) | IDs from the detected list, or `none` | `none` |
| Create a Git repository if missing (`--git-init`) | yes or no | no |
| For a parent folder: which children to install into | list of child folders | none |

## Steps

No step in this SOP changes a file. The single verification is step 9.

1. **Check the runtime.**

   ```text
   node --version
   git --version
   ```

   Node.js must meet the minimum version stated in `<package>/README.md`. Git is needed for every scenario except an empty folder that the human chooses to leave without Git.

2. **Check the package.** Run from the package root:

   ```text
   node bin/harness.mjs self-check
   ```

   Expected: exit code 0 and a line saying every file matches `MANIFEST.sha256`.

3. **Record the starting state of the target.** In a Git repository:

   ```text
   git -C <project> status --porcelain
   git -C <project> rev-parse HEAD
   ```

   In a folder without Git, record a listing with hashes.

   PowerShell:

   ```powershell
   Get-ChildItem -LiteralPath <project> -Recurse -File -Force | Get-FileHash -Algorithm SHA256 | Select-Object Hash, Path
   ```

   POSIX:

   ```sh
   find <project> -type f -exec sha256sum {} +
   ```

4. **Run preflight.**

   ```text
   node <package>/bin/harness.mjs preflight --target <project>
   ```

   It reports, as plain lines:

   - the situation: `existing-project`, `empty-folder`, `multi-project-parent` or `already-installed`;
   - whether the target is a Git repository, where its root is, and whether the tree is clean;
   - whether a parent directory is itself a Git repository that contains the target;
   - the collision inventory: for every path the install could touch (`SPECIFICATION.md` section 3.2), whether it exists and what would happen to it;
   - the ancestor scan: every `AGENTS.md`, `AGENTS.override.md`, `CLAUDE.md`, `.claude/CLAUDE.md`, `CLAUDE.local.md` and `GEMINI.md` in any directory above the target;
   - findings from `SPECIFICATION.md` section 5.4;
   - detected stacks and candidate project commands, each with its source;
   - tool folders already present (`.codex/`, `.claude/`, `.agents/`, `.gemini/`) and whether their JSON files parse.

5. **Read the findings against the stop conditions below.** If any applies, stop and report it to the human with the exact line from the preflight output.

6. **Explain to the human what the install will do**, in plain terms: which files will be created, which existing files get a marked block or merged keys, that nothing outside the listed paths changes, and how it is undone.

7. **HUMAN: answer the inputs.** The agent asks for each input in the table and states the default. Specific points the agent must say out loud:

   - Hooks run commands with the user's full permissions. Installing them is a grant of code execution, and they do nothing until the human trusts the project and reviews the hooks in the tool. (S) [Claude Code hooks](https://code.claude.com/docs/en/hooks), [Codex hooks](https://learn.chatgpt.com/docs/hooks)
   - Choosing `claude` adds a `CLAUDE.md` and copies of the skills under `.claude/skills/`.
   - Choosing `antigravity` adds no files.
   - `gemini-legacy` is for the legacy Gemini CLI only. (S) It was replaced by Antigravity CLI for most accounts on 2026-06-18, [Google Developers Blog](https://developers.googleblog.com/an-important-update-transitioning-gemini-cli-to-antigravity-cli/).
   - Each detected command is shown with its source. The human confirms only the ones that are correct and safe to run. Confirmed commands will be run twice during install to capture the baseline.

8. **Choose the procedure.**

   | Situation | Go to |
   |---|---|
   | `existing-project` | `SOP-01-install-existing-project.md` |
   | `empty-folder` | `SOP-02-install-empty-folder.md` |
   | `multi-project-parent` | `SOP-03-install-multi-project-parent.md` |
   | `already-installed` | `SOP-04-upgrade.md` |

9. **Verify that nothing changed.** Repeat step 3 and compare. The Git status and `HEAD`, or the hash listing, must be identical to the first record.

## Stop conditions

Stop, report, and do not continue to an install SOP until the human has decided:

| # | Condition | Why | Options to offer |
|---|---|---|---|
| S1 | `self-check` fails. | The package is not what it claims to be. | Get a clean copy of the package. |
| S2 | Node.js is missing or too old. | The CLI cannot run. | The human installs Node.js. The agent does not install runtimes. |
| S3 | The Git tree is not clean. | The install diff would mix with other changes. | The human commits or stashes. |
| S4 | A parent directory is a Git repository that contains the target as a plain folder. | Monorepo: not supported in version 1 (decision D-20). | Install once at the repository root, or stop. |
| S5 | `.harness/` exists without a valid manifest. | Another tool may own it. | The human inspects and removes or renames it. |
| S6 | `AGENTS.override.md` exists in the target root. | (S) Codex reads it in place of `AGENTS.md`, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md); the harness block would not load. | The human merges it into `AGENTS.md`, or accepts that Codex will not see the harness, or stops. |
| S7 | `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` exists in an ancestor directory and `claude` was chosen. | (S) It loads into every session below it and suppresses native `AGENTS.md` reading, [Claude Code memory](https://code.claude.com/docs/en/memory). | Continue knowing this; or the human adds a `claudeMdExcludes` entry to their own settings; or the human moves the file. The agent only proposes. |
| S8 | `CLAUDE.md` in the target is a symlink. | It is never written through. | The human replaces it with a real file, or drops the `claude` adapter. |
| S9 | A JSON file that would receive merged keys does not parse. | The installer never repairs files. | The human fixes the file. |
| S10 | A managed-block marker is present without its pair, or twice. | The file was hand-edited or half-installed. | The human repairs the markers; then SOP-04 or SOP-05. |
| S11 | A skill folder named `hx-*` exists that the manifest does not list. | Name collision. | The human renames or removes it. |
| S12 | `.codex/config.toml` has an inline `[hooks]` table and `hooks-codex` was chosen. | (S) One format per layer, [Codex hooks](https://learn.chatgpt.com/docs/hooks). | Install without `hooks-codex` and give the human the entries to add by hand. |
| S13 | The target is the user's home directory, a drive root, or a folder that holds a user-level agent folder. | Out of scope; too broad. | Choose a project folder. |
| S14 | The agent cannot write to `.codex/` or `.agents/` in the target because of its own sandbox. | (S) Codex documents these as read-only under its default sandbox on some configurations, [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security). `UNVERIFIED` which configurations (Q5). | The human approves the writes when prompted, or runs the apply command in their own terminal. The agent never changes sandbox or approval settings. |

Report-only findings (do not stop, but tell the human): an ancestor or user-level `AGENTS.md`; an existing `.codex/skills/` folder; an existing oversized `AGENTS.md`; an existing `docs/` tree; detected commands that could not be confirmed.

## Human-only steps

- Step 7, all inputs.
- Every decision under "Stop conditions".
- Installing Node.js or Git.
- Any edit to a user-level settings file.

## Rollback

None needed: this SOP changes nothing. If step 9 shows a difference, stop and report it; something other than this SOP changed the target.

## Completion checklist

- [ ] `self-check` passed.
- [ ] Preflight ran and its output was shown to the human.
- [ ] No stop condition is open.
- [ ] Adapters, hooks, confirmed commands and the Git decision are recorded.
- [ ] The procedure to follow is chosen.
- [ ] The target is byte-for-byte unchanged.
