# SOP-01: Install into an existing project

Status: design draft, 2026-12-11. The harness is not built. Every `node ... harness.mjs` command below is the **intended interface** defined in `SPECIFICATION.md` section 10; none has been executed. Conventions, placeholders and labels are those of `SOP-00-preflight.md`.

## Purpose

Add the harness to a working project without changing how the project builds, tests or runs, and with every change announced beforehand and recorded afterwards.

## Scope

One project that already has files and is a Git repository. A project folder without Git is handled here too, with the differences marked "no Git". Projects under a shared parent folder use SOP-03, which calls this SOP once per project.

## Preconditions

1. SOP-00 is complete for this target, with situation `existing-project` and no open stop condition.
2. The Git working tree is clean.
3. The human has chosen adapters, hooks and the commands to confirm.
4. No agent session other than the installing one is working in the project.

## Inputs

From SOP-00: `<project>`, `--adapters`, `--components`, `--confirm-commands`. Example values used below: adapters `codex,claude,antigravity`, component `hooks-codex`, commands `lint,typecheck,test`.

## Steps

1. **HUMAN (recommended): create a branch for the install.**

   ```text
   git -C <project> switch -c chore/harness-install
   ```

   Check: `git -C <project> status --porcelain` prints nothing.

2. **Produce the plan.** This writes nothing.

   ```text
   node <package>/bin/harness.mjs install --target <project> --adapters codex,claude,antigravity --components hooks-codex --confirm-commands lint,typecheck,test --dry-run
   ```

   The output lists every action in order (create file, insert block, merge key), each with its path, ownership class and reason, then the commands that will be run for the baseline, then a line `plan_hash=<hash>`.

   Check: `git -C <project> status --porcelain` still prints nothing.

3. **Review the plan against this list** before showing it to the human:

   - Every path is inside `<project>` and appears in `SPECIFICATION.md` section 3.2.
   - No dependency manifest, lockfile, source file, CI file or existing document is listed.
   - `AGENTS.md`: action is "insert block `core`" if the file exists, "create" if not. Never "replace".
   - `CLAUDE.md` (if `claude` was chosen): "create" with one line, or "insert block `claude-import`" into the existing file.
   - `.gitignore` and `.gitattributes`: "insert block" only.
   - `.codex/hooks.json` or `.claude/settings.json` (if hooks were chosen): "merge keys", with the exact values shown.
   - Seeded files that already exist are listed as "skip (exists)".
   - The baseline commands are exactly the confirmed ones.

   If anything else appears, stop (condition S1 below).

4. **HUMAN: approve the plan.** The agent shows the full plan and the `plan_hash`. The human approves it explicitly or asks for changes. A change of options means returning to step 2. The agent MUST NOT proceed on silence and MUST NOT approve for the human.

5. **Apply the approved plan.** Same options as step 2, with `--apply` and the hash:

   ```text
   node <package>/bin/harness.mjs install --target <project> --adapters codex,claude,antigravity --components hooks-codex --confirm-commands lint,typecheck,test --apply --plan-hash <hash>
   ```

   The installer, in this order: recomputes the plan and stops if its hash differs; runs each confirmed command once and records the result ("before"); in a folder without Git, copies every file it will change to `.harness/local/backups/<backup_id>/`; writes the files; runs the confirmed commands again ("after") and compares; writes `.harness/state/baseline.json`; writes `.harness/manifest.json` last; runs `doctor`.

   Check: exit code 0, and the last lines report `baseline unchanged` and the `doctor` result.

   If the agent's sandbox refuses the writes to `.codex/` or `.agents/`, stop (condition S14 of SOP-00): the human approves the writes or runs this command in their own terminal.

6. **Check that the changed paths are exactly the planned paths.**

   ```text
   git -C <project> status --porcelain
   ```

   Compare the listed paths with the plan. Every path in one list must be in the other; ignored paths under `.harness/local/` do not appear. Then check that line endings did not cause extra changes:

   ```text
   git -C <project> diff --stat
   ```

   Check: no file outside the plan is listed. In a folder without Git, repeat the hash listing from SOP-00 step 3 and compare: only planned paths differ.

7. **Check idempotence.** Run the dry run from step 2 again.

   Check: the plan has zero actions.

8. **Check the project still behaves the same.** The installer already compared the baseline. As an independent check, run the project's usual test command by hand once and compare with what it did before the install.

   Check: same result as before the install.

9. **Run the harness's own checks.**

   ```text
   node .harness/bin/harness.mjs doctor
   node .harness/bin/harness.mjs verify
   ```

   Run from `<project>`. Check: `doctor` exits 0 (warnings such as open human steps are expected); `verify` exits 0, with pre-existing failures shown as `baseline-red`.

10. **HUMAN: review the diff and commit.** The human reads `git diff` and the new files, then commits the install as one commit with nothing else in it:

    ```text
    git -C <project> add -A
    git -C <project> commit -m "chore(harness): install 0.1.0"
    ```

    Check: `git -C <project> status --porcelain` prints nothing.

11. **Continue with `SOP-06-post-install-verification.md`**, which covers trust, hook review and the per-tool checks.

## Stop conditions

| # | Condition | Action |
|---|---|---|
| S1 | The plan lists a path that is not in the specification, or an action other than those in step 3. | Stop. Do not apply. Report the line. |
| S2 | `--apply` reports that the plan hash differs. | Something changed since approval. Return to step 2. |
| S3 | The installer reports `baseline changed`. | The install altered the project's behaviour. Roll back; report which command differs. |
| S4 | Step 6 shows a changed path that is not in the plan. | Roll back; report the path. If the only differences are line endings, report that separately. |
| S5 | Step 7 shows a non-empty plan. | The install is not idempotent. Roll back; report the actions listed. |
| S6 | `doctor` reports a failure. | Do not commit. Report the failing check ID. Roll back unless the human decides otherwise. |
| S7 | A confirmed command hangs or asks for input during baseline capture. | Stop the installer. Remove that command from `--confirm-commands` and return to step 2. |
| S8 | Any write is refused. | Do not retry with different settings. Report and wait (SOP-00 condition S14). |

On any stop, the agent does not attempt a repair by editing files itself.

## Human-only steps

- Step 1 (branch), step 4 (approval), step 10 (review and commit).
- Confirming which project commands are correct and safe to run.
- Approving sandbox prompts for writes to `.codex/` and `.agents/`.
- Everything in SOP-06 that concerns trust and hooks.
- Any destructive Git command in "Rollback".

## Rollback

Before the commit in step 10:

1. Preferred: let the harness remove what it recorded.

   ```text
   node <package>/bin/harness.mjs uninstall --target <project> --dry-run --purge
   node <package>/bin/harness.mjs uninstall --target <project> --apply --plan-hash <hash> --purge
   ```

   Check: `git -C <project> status --porcelain` prints nothing.

2. If the manifest was never written (the installer stopped part-way), **HUMAN** discards the changes with Git. These commands delete uncommitted work; the human runs them or confirms the exact lines:

   ```text
   git -C <project> restore .
   git -C <project> clean -fd
   ```

   `clean` removes every untracked file, not only the harness's. The human checks `git -C <project> clean -nd` first.

3. No Git: `node <package>/bin/harness.mjs rollback --target <project> --backup <backup_id>` restores the copies taken in step 5; files the installer created are listed for the human to delete.

After the commit: **HUMAN** reverts the install commit.

```text
git -C <project> revert <install commit>
```

## Completion checklist

- [ ] The plan was approved by the human and applied with its hash.
- [ ] Changed paths equal planned paths.
- [ ] A second dry run is empty.
- [ ] The baseline is unchanged and recorded; known failures are marked.
- [ ] `doctor` exits 0; `verify` exits 0.
- [ ] No dependency manifest or lockfile changed.
- [ ] The install is one commit.
- [ ] SOP-06 is started.
