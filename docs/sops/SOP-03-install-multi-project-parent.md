# SOP-03: Install into the projects under a parent folder

Status: design draft, 2026-12-11. The harness is not built. Every `node ... harness.mjs` command below is the **intended interface** defined in `SPECIFICATION.md` section 10; none has been executed. Conventions, placeholders and labels are those of `SOP-00-preflight.md`.

## Purpose

Give each project under a shared parent folder its own complete, independent harness, so that an agent working in one project is not affected by any other project or by anything in the parent.

## Scope

A parent folder whose child folders are separate projects, each its own Git repository or about to become one. Version 1 does not support a monorepo, where the parent is one repository and the children are folders inside it (decision D-20 in `ARCHITECTURE.md`).

This SOP installs nothing itself. It decides which children to install into, runs SOP-00 and then SOP-01 or SOP-02 once per child, and checks isolation afterwards.

## Preconditions

1. The package passed `self-check` (SOP-00 step 2).
2. The human has named the parent folder.
3. The agent can read the parent and every child.

## Inputs

| Input | Values |
|---|---|
| `<parent>` | The parent folder |
| Children to install into | Chosen by the human in step 3 |
| Per child: adapters, hooks, commands to confirm | Asked per child; the human may say "same as the first" |
| Workspace registry | Whether to write `.harness-workspace.json` in the parent (default: no) |

## Isolation rules

These hold throughout (D; basis in `ARCHITECTURE.md` section 9.4):

1. Nothing an agent loads is written in the parent: no `AGENTS.md`, no `CLAUDE.md`, no `.agents/`, `.codex/`, `.claude/` or `.gemini/` folder, no skills.
2. Each child gets a full copy of the harness. Children share no files and do not refer to each other or to the parent.
3. Each child has its own plan, approval, apply, verification and commit.
4. A failure in one child stops that child only.
5. The only file the harness may write in the parent is `.harness-workspace.json`, and only when the human asks.

## Steps

1. **Record the parent's starting state.**

   PowerShell:

   ```powershell
   Get-ChildItem -LiteralPath <parent> -Force | Select-Object Name
   ```

   POSIX:

   ```sh
   ls -A <parent>
   ```

2. **Scan the parent.** This writes nothing.

   ```text
   node <package>/bin/harness.mjs workspace scan --parent <parent>
   ```

   It reports: whether the parent or any directory above it is a Git repository; instruction files in the parent and above (`AGENTS.md`, `AGENTS.override.md`, `CLAUDE.md`, `.claude/CLAUDE.md`, `CLAUDE.local.md`, `GEMINI.md`); tool folders in the parent; and one line per immediate child folder with: is it a Git repository, is it empty, does it already have a harness and at which version.

   Check: the listing from step 1 is unchanged.

3. **HUMAN: choose the children.** The agent shows the scan and asks which children to install into. Children that already have a harness are offered SOP-04 instead. Children without `.git` are offered `git init` (through SOP-02 or by the human) or are skipped.

4. **Report parent-level findings before touching any child.**

   - A `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` in the parent or above: (S) Claude Code loads it in every child session, and it stops Claude Code from reading a child's `AGENTS.md` natively, [Claude Code memory](https://code.claude.com/docs/en/memory). With the harness's `CLAUDE.md` stub in each child the child's instructions still load, but the parent file loads too. The agent proposes, and does not apply, a `claudeMdExcludes` entry for the human's own settings.
   - An `AGENTS.md` in the parent: (S) Codex starts its walk at the project root, the directory with `.git`, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). By that rule a parent file above a child repository is not in the child's chain; this is an inference from the documentation and has not been executed (T12). (S) Antigravity reads from the workspace folder up to the `.git` root, [Antigravity customization discovery](https://antigravity.google/docs/customization-discovery/). It is reported, not changed.
   - A user-level instruction file: reported, not changed. It applies to every project by the tool's own design.
   - Tool folders in the parent (`.claude/`, `.codex/`, `.agents/`): reported. The harness does not write to them.

5. **For each chosen child, one at a time**, in the order the human gives:

   1. Run SOP-00 from step 3 with `<project>` set to the child. Ask the human for the inputs, or reuse the previous child's with their agreement.
   2. Follow SOP-01 (existing project) or SOP-02 (empty folder) completely, including the human's approval of that child's plan and that child's commit.
   3. Check: that child's completion checklist is fully ticked.
   4. Check: the parent listing from step 1 is unchanged.
   5. Record the result (installed, skipped, failed and why) and move to the next child. Do not carry a failure forward: a failed child is rolled back by its own SOP and the others continue.

   There is no batch mode. One approved plan never covers two children (D).

6. **Check isolation.** After the last child:

   ```text
   node <package>/bin/harness.mjs workspace scan --parent <parent>
   ```

   Check, from the scan and by inspection:

   - every installed child reports its own harness version and a passing `doctor`;
   - the parent listing equals step 1;
   - no file under any child's `.harness/`, `.agents/`, `.claude/` or `.codex/` contains a path that leaves that child (the manifest schema forbids it; `doctor` check DR-16 confirms it).

7. **HUMAN, optional: write the workspace registry.**

   ```text
   node <package>/bin/harness.mjs workspace scan --parent <parent> --write
   ```

   Check: exactly one new file, `.harness-workspace.json`, exists in the parent, and it lists the installed children with relative paths. It can be deleted at any time; a later scan rebuilds it.

8. **Run `SOP-06-post-install-verification.md` in each installed child.** Trust is granted per child.

## How to work afterwards

Tell the human (D):

- Start the agent inside the project folder, not in the parent. Started in the parent, a tool sees no harness and, for Codex outside any repository, a read-only sandbox by default.
- Trust each project folder separately. Do not trust the parent. (S) Gemini CLI's "Trust parent folder" option trusts every subdirectory, [Gemini CLI trusted folders](https://geminicli.com/docs/cli/trusted-folders/).
- Upgrade and uninstall each project separately (SOP-04, SOP-05). Projects may be on different harness versions.

## Stop conditions

| # | Condition | Action |
|---|---|---|
| S1 | The parent, or a directory above it, is a Git repository that contains the children as plain folders. | Monorepo. Stop. Offer one install at the repository root with SOP-01, or nothing. |
| S2 | A chosen child is inside another child's repository (nested repositories, submodules). | Stop for that child and ask. (S) How Codex resolves a `.git` nested in another repository is `UNVERIFIED` (Q4). |
| S3 | The parent is the user's home folder or a drive root. | Stop. Ask for a narrower parent, or install per project with SOP-01. |
| S4 | A child's SOP hits one of its own stop conditions. | That child stops and is rolled back by its SOP. Continue with the next child only after telling the human. |
| S5 | Any file appears or changes in the parent during step 5. | Stop everything. Report the path. The harness does not write there; something else did, or the installer is at fault. |
| S6 | The human asks for shared instructions or shared skills across the children. | Not supported in version 1. Explain that each tool has its own user-level location for that, which the harness does not manage. |

## Human-only steps

- Step 3 (choice of children), step 7 (workspace registry).
- For every child: all human-only steps of SOP-00, SOP-01 or SOP-02, and SOP-06.
- Any change to a parent-level or user-level file, including `claudeMdExcludes`.
- `git init` in a child.

## Rollback

Per child, by that child's SOP (SOP-01 or SOP-02 "Rollback", or SOP-05). The parent needs none, except deleting `.harness-workspace.json` if it was written:

PowerShell:

```powershell
Remove-Item -LiteralPath <parent>/.harness-workspace.json
```

POSIX:

```sh
rm <parent>/.harness-workspace.json
```

## Completion checklist

- [ ] The parent was scanned and its findings were reported to the human.
- [ ] The human chose the children.
- [ ] Each chosen child has a result: installed and checked, skipped, or failed and rolled back.
- [ ] Each installed child has its own commit and its own passing `doctor`.
- [ ] The parent contains nothing new, or only `.harness-workspace.json` at the human's request.
- [ ] No child refers to a path outside itself.
- [ ] SOP-06 was run in each installed child.
