# SOP-05: Uninstall and rollback

Status: design draft, 2026-12-11. The harness is not built. Every `node ... harness.mjs` command below is the **intended interface** defined in `SPECIFICATION.md` section 10; none has been executed. Conventions, placeholders and labels are those of `SOP-00-preflight.md`.

## Purpose

Remove the harness from a project, or undo a specific install or upgrade, leaving the project's own files exactly as they are.

## Scope

Two different operations:

- **Uninstall** (part A): remove the harness from a project where it has been in use. Project work done since the install is kept.
- **Rollback** (part B): undo one install or upgrade that has just been made or has gone wrong, returning the project to the state before it.

To remove only one component (for example the hooks), use `node .harness/bin/harness.mjs component disable <id> --dry-run`, then `--apply --plan-hash <hash>` after the human approves: the same steps as part A, for that component's files only.

## Preconditions

1. The Git tree is clean (part A; part B before-commit rollback is the exception).
2. No agent session is working in the project.
3. For part A: `.harness/manifest.json` exists. Without it, see stop condition S1.

## Inputs

| Input | Values | Default |
|---|---|---|
| `<project>` | The project root | none |
| Keep or purge | Keep seeded files and state, or `--purge` | keep |
| For rollback | The install or upgrade commit, or a `<backup_id>` | none |

## What uninstall removes and keeps

From `SPECIFICATION.md` section 3.1 (D):

| Class | Without `--purge` | With `--purge` |
|---|---|---|
| Owned files (`.harness/bin/`, schemas, guide, templates, skills, a `CLAUDE.md` the installer created) | Deleted if unmodified; kept and reported if modified. | Same. |
| Managed blocks (`AGENTS.md`, `.gitignore`, `.gitattributes`, an existing `CLAUDE.md`) | Block removed; the rest of the file untouched. A file the installer created that is now empty is deleted. | Same. |
| Merged keys (`.codex/hooks.json`, `.claude/settings.json`, `.gemini/settings.json`) | Exactly the recorded values removed. A file the installer created that is now empty is deleted. | Same. |
| Seeded files and state (`.harness/profile.json`, `.harness/state/**`) | Kept. | Deleted. |
| Local files (`.harness/local/**`) | Deleted, except `backups/` in a target without Git. | Same. |
| The manifest | Kept as long as any seeded file remains, rewritten to list only what remains. | Deleted. |
| Seeded project documents (`docs/conventions.md`, the `.gitkeep` files) | Kept. | Deleted only if unmodified since install. |
| Everything the project added (plans, decision records, other documents) | Kept; not in the manifest. | Kept. |

Plans, decision records and project conventions are project knowledge. Uninstall never deletes a plan or a decision record (D).

## Part A: uninstall

1. **Record the current state.** Run from `<project>`:

   ```text
   git status --porcelain
   git rev-parse HEAD
   node .harness/bin/harness.mjs doctor
   ```

   Note any file `doctor` reports as modified.

2. **HUMAN: choose keep or purge.** Explain the table above. Without `--purge`, the feature registry, progress files and baseline stay in the repository as plain files and the harness can be installed again later on top of them.

3. **Produce the plan.** This writes nothing.

   ```text
   node <package>/bin/harness.mjs uninstall --target <project> --dry-run
   ```

   Add `--purge` if chosen. The installed copy can produce the same plan if the package is not at hand: `node .harness/bin/harness.mjs uninstall --dry-run`, run from the project.

   The plan lists every file to delete, every block to remove, every key to remove, every file kept because it was modified, and every file kept because it is seeded. It ends with `plan_hash=<hash>`.

   Check: `git status --porcelain` prints nothing.

4. **Review the plan.** Every path must be one the manifest records. No source file, document with content, dependency file or lockfile may be listed for deletion.

5. **HUMAN: approve the plan.** The agent MUST NOT approve for the human.

6. **Apply.**

   ```text
   node <package>/bin/harness.mjs uninstall --target <project> --apply --plan-hash <hash>
   ```

   Add `--purge` if it was in the approved dry run. In a folder without Git the installer first copies everything it will change or delete to `.harness/local/backups/<backup_id>/`, keeps that folder, and names it in its output; the human deletes it when satisfied.

   Check: exit code 0.

7. **Check the result.**

   ```text
   git -C <project> status --porcelain
   git -C <project> diff --stat
   ```

   Check: changed and deleted paths equal the plan. `AGENTS.md`, if it existed before the harness, differs from the committed version only by the removed block. The JSON settings files still parse and contain everything that was not the harness's.

   PowerShell:

   ```powershell
   Get-Content -Raw -LiteralPath <project>/.claude/settings.json | ConvertFrom-Json | Out-Null
   ```

   POSIX:

   ```sh
   node -e "JSON.parse(require('fs').readFileSync(process.argv[1],'utf8'))" <project>/.claude/settings.json
   ```

8. **Check the project still behaves the same.** Run the project's usual build and test commands by hand. Check: same result as before the uninstall.

9. **HUMAN: review and commit.**

   ```text
   git -C <project> add -A
   git -C <project> commit -m "chore(harness): uninstall"
   ```

10. **HUMAN, optional clean-up outside the project.** The harness never wrote there, so it removes nothing there. The human may remove the project's trust entry from their Codex user configuration and any `claudeMdExcludes` entry they added. If a parent folder has `.harness-workspace.json`, re-run `workspace scan --parent <parent> --write` or delete the file.

11. **Restart any agent session** so it stops using the removed instructions and skills.

## Part B: rollback of an install or upgrade

Choose the first case that applies.

| Case | Procedure |
|---|---|
| B1. The install or upgrade was applied but not committed, and the manifest exists. | For an install: part A with `--purge`. For an upgrade: **HUMAN** discards the uncommitted changes (commands below). |
| B2. The installer stopped part-way and wrote no manifest. | **HUMAN** discards the uncommitted changes (commands below). |
| B3. The install or upgrade was committed. | **HUMAN** reverts that commit: `git -C <project> revert <commit>`. |
| B4. The project has no Git. | `node <package>/bin/harness.mjs rollback --target <project> --backup <backup_id>`. Restores every backed-up file and lists the files the installer created, which the human deletes or the installer deletes on confirmation. |

Discarding uncommitted changes deletes work. The human runs these or confirms the exact lines, after checking what `clean` would remove:

```text
git -C <project> clean -nd
git -C <project> restore .
git -C <project> clean -fd
```

`clean -fd` removes every untracked file in the project, not only the harness's. If the project has other untracked files that must stay, delete the harness paths by name from the plan instead.

After any rollback:

1. `git -C <project> status --porcelain` prints nothing (cases B1 to B3).
2. The project's own test command gives the result it gave before the install or upgrade.
3. If the harness is still installed (rollback of an upgrade): `node .harness/bin/harness.mjs doctor` exits 0, and the human reviews hooks again if hook entries changed back.

## Stop conditions

| # | Condition | Action |
|---|---|---|
| S1 | `.harness/manifest.json` is missing or invalid. | Do not guess what to delete. Offer rollback case B3 if the install commit is known; otherwise the human removes the paths listed in `SPECIFICATION.md` section 3.2 by hand, reviewing each. |
| S2 | A managed block's markers are broken or duplicated. | Stop. The human repairs or removes the block by hand; then re-run the dry run. |
| S3 | A settings file with merged keys no longer parses. | Stop. The human fixes the file. The installer never repairs it. |
| S4 | The plan lists a path the manifest does not record. | Stop. Do not apply. |
| S5 | A recorded merged value is no longer present in its file. | Report it as "already removed"; continue. Not a failure. |
| S6 | An owned file was modified. | It is kept and reported. The human decides whether to delete it. Not a failure. |
| S7 | Step 7 shows a change outside the plan. | Stop. Restore with Git; report the path. |
| S8 | The revert in case B3 conflicts. | Stop. The human resolves it; later commits touched the same lines. |

## Human-only steps

- Keep-or-purge decision; plan approval; review and commit.
- Every Git command that discards or reverts work.
- Deleting kept files that were modified.
- Any change in user-level tool settings.

## Completion checklist

Uninstall:

- [ ] The human chose keep or purge.
- [ ] The plan was approved and applied with its hash.
- [ ] Changed paths equal planned paths; nothing outside the manifest was touched.
- [ ] Shared files kept all of their own content and still parse.
- [ ] Plans, decision records and project conventions are still present.
- [ ] The project's own commands give the same result as before.
- [ ] The uninstall is one commit; sessions were restarted.

Rollback:

- [ ] The case (B1 to B4) was identified.
- [ ] The human ran or confirmed every destructive command.
- [ ] The tree matches the state before the install or upgrade.
- [ ] The project's own commands give the same result as before.
