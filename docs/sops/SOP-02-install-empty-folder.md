# SOP-02: Install into an empty folder

Status: design draft, 2026-12-11. The harness is not built. Every `node ... harness.mjs` command below is the **intended interface** defined in `SPECIFICATION.md` section 10; none has been executed. Conventions, placeholders and labels are those of `SOP-00-preflight.md`.

## Purpose

Set up the harness as the first content of a new project, before any stack is chosen, so that the first working session already has instructions, state files and a verify command.

## Scope

A folder that is empty or holds only a `.git/` folder, a `README`, a `LICENSE` or a `.gitignore`. Anything more is an existing project: use SOP-01. This SOP does not choose a language, create application code or scaffold a framework.

## Preconditions

1. SOP-00 is complete for this target, with situation `empty-folder` and no open stop condition.
2. The human has chosen adapters and hooks.
3. The human has decided whether the folder becomes a Git repository.

## Inputs

From SOP-00: `<project>`, `--adapters`, `--components`, and the Git decision. There are no project commands to confirm yet, so `--confirm-commands none`.

## Why Git comes first

(S) Codex gives a folder that is not version-controlled a read-only sandbox by default, and `codex exec` refuses to run outside a Git repository unless told otherwise, [Approvals and security](https://learn.chatgpt.com/docs/agent-approvals-security), [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode). (S) Codex finds the project root by looking for `.git`; without one it checks only the current directory, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). (S) Claude Code keys workspace trust on the repository root, [Claude Code settings](https://code.claude.com/docs/en/settings). A Git repository also gives the install a clean rollback. Creating one is still the human's decision (D).

## Steps

1. **Confirm the folder is empty.**

   PowerShell:

   ```powershell
   Get-ChildItem -LiteralPath <project> -Force
   ```

   POSIX:

   ```sh
   ls -A <project>
   ```

   Check: nothing is listed beyond `.git`, a `README`, a `LICENSE` or a `.gitignore`.

2. **HUMAN: decide on Git.** Three outcomes:

   - The folder already has `.git/`: continue.
   - The human agrees to create a repository: pass `--git-init` in steps 3 and 5. The installer then runs `git init` as the first action of the plan. The human may instead run `git init` themselves now.
   - The human declines: continue without Git. `hooks-codex` cannot be installed in that case, because its command line needs Git. Say plainly that Codex will treat the folder as read-only by default, that rollback will use file backups, and that the "no Git" checks apply.

3. **Produce the plan.** This writes nothing.

   ```text
   node <package>/bin/harness.mjs install --target <project> --adapters codex --confirm-commands none --git-init --dry-run
   ```

   Check: the folder listing from step 1 is unchanged. The plan's first action is `git init` (only with `--git-init`). Every other action is "create". The plan ends with `plan_hash=<hash>`.

4. **HUMAN: approve the plan.** The agent shows the full plan and the hash. The agent MUST NOT approve for the human.

5. **Apply the approved plan.**

   ```text
   node <package>/bin/harness.mjs install --target <project> --adapters codex --confirm-commands none --git-init --apply --plan-hash <hash>
   ```

   Check: exit code 0. The output reports an empty baseline (no confirmed commands) and the `doctor` result.

6. **Check what was created.**

   ```text
   git -C <project> status --porcelain
   ```

   Check: the listed paths equal the plan's paths. No Git: list the folder and compare with the plan.

7. **Check the starting state is honest.** Run from `<project>`:

   ```text
   node .harness/bin/harness.mjs doctor
   node .harness/bin/harness.mjs verify
   ```

   Check: `doctor` exits 0 with the warning `profile incomplete`. `verify` exits 0 with a warning that no project command is confirmed. `.harness/profile.json` has an empty `stacks` list and every `cmd` null. `AGENTS.md` contains the placeholder headings and the `core` block and no invented content.

8. **Check idempotence.** Run the dry run from step 3 again. Check: zero actions.

9. **HUMAN: make the first commit.**

   ```text
   git -C <project> add -A
   git -C <project> commit -m "chore(harness): install 0.1.0"
   ```

   Check: `git -C <project> status --porcelain` prints nothing.

10. **Continue with `SOP-06-post-install-verification.md`.**

## After the stack is chosen

These are not install steps; they are the follow-up that makes the harness useful. Each is a normal working-session task.

1. When the project has a build, test or lint command, the **HUMAN** adds it to `.harness/profile.json` `commands` with `confirmed: true`, or asks the agent to add it and confirms the exact line.
2. Run `node .harness/bin/harness.mjs baseline capture` once the first commands exist. The profile change and the new baseline are protected changes; the human accepts them with `accept` as `verify` instructs.
3. Fill the placeholder sections of `AGENTS.md` with the real commands and the few rules an agent could not infer. Keep it short (`CONVENTIONS.md` section 2).
4. If the human wants the feature list written up front for a new project, do it now with `feature add`, one feature per behaviour with acceptance statements. There is no minimum number.

Until step 1 is done, `verify` checks only harness state. It says so on every run.

## Stop conditions

| # | Condition | Action |
|---|---|---|
| S1 | Step 1 finds other files. | This is an existing project. Go back to SOP-00 and use SOP-01. |
| S2 | The folder is inside another Git repository. | SOP-00 condition S4. Stop and ask. |
| S3 | The plan contains an action that is not `git init` or "create". | Stop. Do not apply. |
| S4 | `--apply` reports that the plan hash differs. | Return to step 3. |
| S5 | `git init` fails or Git is not installed and the human wanted Git. | Stop. The human installs Git or chooses to continue without it. |
| S6 | `doctor` reports a failure. | Do not commit. Report the check ID. Roll back. |
| S7 | A write is refused by the agent's sandbox. | (S) Expected for Codex in a folder without version control. The human runs `git init` and restarts the agent session, approves the writes, or runs the apply command in their own terminal. |

## Human-only steps

- Step 2 (Git decision), step 4 (approval), step 9 (first commit).
- Confirming project commands later.
- Everything in SOP-06 that concerns trust and hooks.

## Rollback

The folder was empty, so rollback is removal.

1. Preferred:

   ```text
   node <package>/bin/harness.mjs uninstall --target <project> --dry-run --purge
   node <package>/bin/harness.mjs uninstall --target <project> --apply --plan-hash <hash> --purge
   ```

   Check: the folder listing equals the listing from step 1, plus `.git/` if `git init` ran. The harness does not remove a `.git/` folder.

2. If the manifest was never written: **HUMAN** deletes the paths the plan listed. The agent provides the list and deletes nothing itself outside that list.

3. **HUMAN**, optional: delete `.git/` if the repository was created only for this install and is not wanted. This destroys the repository; the agent does not do it.

## Completion checklist

- [ ] The folder was confirmed empty.
- [ ] The Git decision was made by the human.
- [ ] The plan was approved and applied with its hash.
- [ ] Created paths equal planned paths.
- [ ] The profile is unknown where nothing is known; nothing about a stack was guessed.
- [ ] `doctor` exits 0 with `profile incomplete`; `verify` exits 0.
- [ ] A second dry run is empty.
- [ ] The install is committed (if Git is used).
- [ ] SOP-06 is started.
