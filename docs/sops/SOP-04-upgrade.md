# SOP-04: Upgrade

Status: design draft, 2026-12-11. The harness is not built. Every `node ... harness.mjs` command below is the **intended interface** defined in `SPECIFICATION.md` section 10; none has been executed. Conventions, placeholders and labels are those of `SOP-00-preflight.md`.

## Purpose

Move one project's harness to a newer package version without losing project state or local edits, and with any change to hooks or instructions made visible to the human.

## Scope

One project that already has the harness. The same procedure, with the same checks, is used to add or remove a component in an installed project (`component enable`, `component disable`): those commands produce a plan and need an approved hash in the same way. Projects under a parent folder are upgraded one at a time.

Downgrades are not supported. To go back, roll back the upgrade (see "Rollback").

## Preconditions

1. The new package is present and passes `self-check`.
2. The project's Git tree is clean.
3. `node .harness/bin/harness.mjs doctor` in the project exits 0 before starting. If it reports modified owned files, those are handled in step 4.
4. No agent session other than the upgrading one is working in the project.

## Inputs

`<package>` (the new version), `<project>`. Adapters and components are taken from the project's manifest; they do not change in an upgrade.

## Steps

1. **Record the current state.** Run from `<project>`:

   ```text
   node .harness/bin/harness.mjs doctor
   node .harness/bin/harness.mjs verify
   git status --porcelain
   git rev-parse HEAD
   ```

   Note the installed version (`.harness/VERSION`) and the `verify` summary line. `verify` changes no tracked file except when a known-failing command passes for the first time, which updates `.harness/state/baseline.json`; if `git status --porcelain` shows that file, commit it before going on.

2. **Read the changelog** between the installed version and the new one: `<package>/CHANGELOG.md`. Look for three headings, which the package is required to use (`SPECIFICATION.md` section 14):

   - **Hooks**: a hook entry changed. (S) Codex ties trust to each hook's hash and skips a changed hook until it is reviewed again, [Codex hooks](https://learn.chatgpt.com/docs/hooks). The human will have to review hooks after this upgrade.
   - **Instruction block**: the `core` block text changed. Agent behaviour may change.
   - **Schemas**: a state file format changed. A migration will run.

   Also check the major version. A major upgrade may rename or remove paths, commands or values.

   Tell the human which of these apply before going on.

3. **Produce the upgrade plan.** This writes nothing.

   ```text
   node <package>/bin/harness.mjs upgrade --target <project> --dry-run
   ```

   For every owned file, managed block and merged key the plan gives one of four results (`SPECIFICATION.md` section 14):

   | Result | Meaning | Planned action |
   |---|---|---|
   | unchanged | Not modified locally; not changed in the new version. | none |
   | replace | Not modified locally; changed in the new version. | replace |
   | locally modified | Modified locally; not changed in the new version. | keep, report |
   | conflict | Modified locally and changed in the new version. | none; the plan cannot be applied |

   It also lists new files to create, files the new version no longer ships (removed only if unmodified), migrations to run, and seeded files (never replaced). It ends with `plan_hash=<hash>`, or with `conflicts=<n>` and no hash.

   Check: `git status --porcelain` prints nothing.

4. **Resolve conflicts, if any.** For each conflicting path:

   ```text
   node <package>/bin/harness.mjs upgrade --target <project> --show <path>
   ```

   prints the new version so it can be compared with the local file. **HUMAN** chooses per path:

   - `--take <path>`: use the new version. The local version is copied to a backup first.
   - `--keep <path>`: keep the local version. It stays reported as locally modified.
   - Or move the local change to where it belongs (`docs/conventions.md`, the profile, `AGENTS.md` outside the block; see `CONVENTIONS.md` section 9), restore the file, and re-run step 3.

   Then repeat step 3 with the chosen flags until the plan has a hash.

5. **HUMAN: approve the plan.** The agent shows the plan, the hash and the changelog points from step 2. The agent MUST NOT approve for the human.

6. **Apply.**

   ```text
   node <package>/bin/harness.mjs upgrade --target <project> --apply --plan-hash <hash>
   ```

   with the same `--keep` and `--take` flags as the approved dry run. The installer recomputes the plan and stops if the hash differs; backs up files it replaces when the target has no Git or `--take` was used; replaces files, blocks and keys; runs migrations; updates `.harness/VERSION`, `registry.json` and the manifest last; resets the human steps of any changed hook component to not done; runs `doctor`.

   Check: exit code 0.

7. **Check that the changed paths are exactly the planned paths.**

   ```text
   git -C <project> status --porcelain
   ```

   Check: every listed path is in the plan and every planned path is listed. No project file outside the harness's paths changed.

8. **Check state survived.** Run from `<project>`:

   ```text
   node .harness/bin/harness.mjs doctor
   node .harness/bin/harness.mjs verify
   node .harness/bin/harness.mjs feature list
   node .harness/bin/harness.mjs status
   ```

   Check: `doctor` exits 0. `verify` gives the same result as in step 1, or differs only where the changelog announced a new check. The feature list and the current-state digest show the same content as before. If a migration ran, the migrated file's `schema_version` is the new one and the file validates.

9. **Check idempotence.** Run step 3 again. Check: zero actions.

10. **HUMAN: review the diff and commit** as one commit with nothing else in it:

    ```text
    git -C <project> add -A
    git -C <project> commit -m "chore(harness): upgrade to <new version>"
    ```

11. **HUMAN, if the changelog listed "Hooks" or a hook component changed:** review and trust the hooks again in each tool, then acknowledge the steps. See `SOP-06-post-install-verification.md` steps 5 to 7.

12. **Restart any running agent session** in the project so it loads the new instructions and skills. (S) Codex reads instruction files at session start and does not reload them, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md).

## Stop conditions

| # | Condition | Action |
|---|---|---|
| S1 | The installed version is newer than the package. | Stop. Downgrade is not supported. |
| S2 | A state file has a `schema_version` the new CLI does not know. | Stop. The project was written by a newer harness. |
| S3 | The manifest is missing or invalid. | Stop. The install cannot be upgraded safely; the human chooses between repairing from Git history and SOP-05 followed by a fresh install. |
| S4 | A conflict is unresolved. | Do not apply. Step 4. |
| S5 | A migration fails. | The installer restores the state file from its backup and stops. Roll back the upgrade; report the error line. |
| S6 | Step 7 shows a path outside the plan. | Roll back; report the path. |
| S7 | `verify` after the upgrade fails where it passed before, and the changelog does not explain it. | Do not commit. Report; roll back unless the human decides otherwise. |
| S8 | A managed block or a settings file was edited by hand so that its markers or JSON are broken. | Stop. The human repairs the file first. |

## Human-only steps

- Choosing `--keep` or `--take` for each conflict (step 4).
- Approving the plan (step 5).
- Reviewing and committing (step 10).
- Reviewing and trusting hooks again (step 11).
- Any destructive Git command in "Rollback".

## Rollback

Before the commit in step 10, **HUMAN** discards the upgrade. These commands delete uncommitted changes; the human runs them or confirms the exact lines after checking `git -C <project> clean -nd`:

```text
git -C <project> restore .
git -C <project> clean -fd
```

After the commit, **HUMAN** reverts it:

```text
git -C <project> revert <upgrade commit>
```

No Git:

```text
node <package>/bin/harness.mjs rollback --target <project> --backup <backup_id>
```

After any rollback: run `doctor` and `verify` from the project and compare with step 1. If hook entries were restored to their earlier text, the human may have to review them again in Codex.

## Completion checklist

- [ ] The changelog was read and its Hooks, Instruction block and Schemas points were told to the human.
- [ ] Every conflict was resolved by the human.
- [ ] The plan was approved and applied with its hash.
- [ ] Changed paths equal planned paths.
- [ ] `doctor` exits 0; `verify` matches the earlier result or the announced changes.
- [ ] Features, progress and plans are intact.
- [ ] A second dry run is empty.
- [ ] The upgrade is one commit.
- [ ] Hooks were reviewed again where needed, and sessions were restarted.
