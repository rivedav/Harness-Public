# SOP-06: Post-install verification

Status: design draft, 2026-12-11. The harness is not built. Every `node ... harness.mjs` command below is the **intended interface** defined in `SPECIFICATION.md` section 10; none has been executed. Conventions, placeholders and labels are those of `SOP-00-preflight.md`. Every statement about what a tool shows or does is a claim from that tool's documentation.

## Purpose

Confirm that an installed harness is intact, that each chosen tool actually loads it, and that the human has done the trust steps no agent may do.

## Scope

Run after SOP-01, SOP-02 and each child of SOP-03, and after SOP-04 when hooks or instructions changed. It can be run at any later time as a health check. Steps 1 to 3 can be done by the agent. Steps 4 to 8 need the human at each tool.

## Preconditions

1. The install or upgrade is applied and committed.
2. The human can start each chosen tool in the project folder.

## Inputs

`<project>`; the adapters and components recorded in `.harness/manifest.json`.

## Steps

1. **Run doctor.** From `<project>`:

   ```text
   node .harness/bin/harness.mjs doctor
   ```

   Check: exit code 0. Expected warnings at this point: open human steps (DR-21); `profile incomplete` in a new project (DR-18); ancestor instruction files if SOP-00 reported them (DR-12). Any failure: stop (S1). The checks are listed in `VERIFICATION.md` section 9.

2. **Run verify, both tiers.**

   ```text
   node .harness/bin/harness.mjs verify
   node .harness/bin/harness.mjs verify --full
   ```

   Check: both exit 0. The last line of each starts with `VERIFY fast pass` or `VERIFY full pass`. Pre-existing failures appear as `baseline-red`. Unconfirmed commands appear as skipped.

3. **Check the things doctor relies on, once, by hand.**

   - `.harness/local/` is ignored:

     ```text
     git -C <project> check-ignore .harness/local/x
     ```

     Check: the path is printed.

   - The session digest works:

     ```text
     node .harness/bin/harness.mjs status
     ```

     Check: it prints the position, next action, blockers, last verify result and the open human steps, in under 60 lines.

   - Steps 1 to 3 wrote only ignored files: `git -C <project> status --porcelain` prints nothing.

4. **HUMAN: restart every agent session in the project.** (S) Codex builds its instruction chain once at session start, [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). The harness assumes the same for the other tools (D).

   Then acknowledge the step:

   ```text
   node .harness/bin/harness.mjs component ack core restart-agent
   ```

5. **HUMAN: per tool, trust the project and confirm the instructions loaded.** Do the rows for the tools that were chosen.

   | Tool | Trust step | Confirm instructions | Confirm skills |
   |---|---|---|---|
   | OpenAI Codex | Start Codex in `<project>` and trust the project when asked. (S) An untrusted project skips project config and hooks, [Codex config basics](https://learn.chatgpt.com/docs/config-file/config-basic). | Run `codex --ask-for-approval never "Summarize the current instructions."` in `<project>`. (S) [Codex AGENTS.md guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). The summary must mention the harness section. | Type `/skills`. (S) [Codex skills](https://learn.chatgpt.com/docs/build-skills). The six `hx-` skills are listed. |
   | Claude Code | Start Claude Code in `<project>` and accept the trust dialog. (S) [Claude Code settings](https://code.claude.com/docs/en/settings) | Run `/status`, or ask "which instruction files are loaded". (S) [Claude Code memory](https://code.claude.com/docs/en/memory). `CLAUDE.md` and the imported `AGENTS.md` must appear. | Ask for the list of available skills; the six `hx-` skills are present. The exact command is not recorded in the research (`UNVERIFIED`). |
   | Antigravity CLI | Trust requirements are `UNVERIFIED` (Q7). Follow what the tool asks. | Ask the agent to summarise its project instructions; the harness section must be mentioned. No documented inspection command was found in the research. | Ask the agent to list its skills. |
   | Gemini CLI (legacy) | Trust the project folder only, never "Trust parent folder". (S) [Gemini CLI trusted folders](https://geminicli.com/docs/cli/trusted-folders/) | Ask the agent to summarise its project instructions; the harness section must be mentioned. | Ask the agent to list its skills. |

   If a tool does not show the harness section, stop (S3).

   Acknowledge per component:

   ```text
   node .harness/bin/harness.mjs component ack adapter-claude trust-project
   ```

6. **HUMAN, only if a hooks component is installed: review and trust the hooks.**

   - Codex: open `/hooks`. (S) Each new or changed hook must be reviewed before it runs, [Codex hooks](https://learn.chatgpt.com/docs/hooks). Compare each harness entry with the text in `SPECIFICATION.md` section 8.5: the command must be exactly `node "$(git rev-parse --show-toplevel)/.harness/bin/harness.mjs" hook <event> --tool codex`. Trust them only if they match.
   - Claude Code: open `/hooks`. (S) [Claude Code hooks](https://code.claude.com/docs/en/hooks). The harness entries call `node` with arguments starting `${CLAUDE_PROJECT_DIR}/.harness/bin/harness.mjs`.
   - Never start a tool with `--dangerously-bypass-hook-trust` to skip this.

   Then:

   ```text
   node .harness/bin/harness.mjs component ack hooks-codex trust-project
   node .harness/bin/harness.mjs component ack hooks-codex review-hooks
   ```

7. **HUMAN, only if a hooks component is installed: confirm the hooks fire.** This is the first point at which hook behaviour is observed rather than read from documentation; note anything that differs.

   1. Start a new session. Check: the session shows the harness status message or the digest in its context. Afterwards, the newest file under `.harness/local/events/` has a `session.start` record with `actor` `hook`.
   2. Ask the agent for a trivial change that passes checks, and let the turn end. Check: the turn ends normally; a `verify.run` record with tier `fast` exists.
   3. Optional gate test, on a scratch branch: ask the agent to introduce a lint error and stop. Check: the turn is continued with the `ERROR` line as the reason, and a `gate.blocked` record exists. Discard the scratch branch afterwards.
   4. Check: no `hook.error` records.

   On Windows, if nothing fires in Codex, the likely cause is the shell used for the hook command, which is `UNVERIFIED` (Q6; `OPEN-QUESTIONS.md` T4). Record what was seen; do not edit the hook entry by hand. Disable the component until it is resolved: `node .harness/bin/harness.mjs component disable hooks-codex --dry-run`, then apply with the human's approval of the plan hash.

8. **HUMAN: commit the acknowledgements.** `component ack` changes `.harness/state/registry.json`.

   ```text
   git -C <project> add .harness/state/registry.json
   git -C <project> commit -m "chore(harness): record post-install steps"
   ```

9. **Final check.**

   ```text
   node .harness/bin/harness.mjs doctor
   ```

   Check: exit code 0 and no open human steps.

## Stop conditions

| # | Condition | Action |
|---|---|---|
| S1 | `doctor` reports a failure. | Stop. Report the check ID. Fix through SOP-04 (re-apply) or SOP-05 (roll back). Do not hand-edit harness-owned files. |
| S2 | `verify` exits 1 on a fresh install. | A built-in check fails on the installer's own output, or the baseline is wrong. Report the `ERROR` line; treat as an installer defect. |
| S3 | A tool does not show the harness instructions. | Check, in order: the session was restarted; the tool was started in the project folder; an `AGENTS.override.md` exists (Codex); `CLAUDE.md` lacks the import or an ancestor file interferes (Claude Code); the project is trusted. Report what was found. |
| S4 | A tool does not list the `hx-` skills. | Codex and Antigravity: check `.agents/skills/hx-*` exists and the session was restarted. Claude Code: check `.claude/skills/hx-*`. Report; this may be a version difference to record in the compatibility table. |
| S5 | A hook entry shown by the tool differs from the specification. | Do not trust it. Stop; treat as tampering or an installer defect. |
| S6 | Hooks do not fire after trust and review. | Record tool version, platform and shell. Disable the hooks component. The harness works without hooks. |
| S7 | The stop gate blocks and never releases. | The cap should release it after three blocks. If it does not, end the session, disable the hooks component and report. |
| S8 | `hook.error` records appear. | Report the `reason` values. Disable the hooks component until fixed. |

## Human-only steps

Steps 4 to 8 in full: restarting sessions, trusting the project in each tool, reviewing and trusting hooks, observing hook behaviour, committing the acknowledgements. The agent may run the `component ack` commands only after the human says the step is done.

## Rollback

This SOP changes only `.harness/state/registry.json` (acknowledgements) and ignored files under `.harness/local/`. To undo an acknowledgement, **HUMAN** reverts the commit from step 8. To undo trust, the human removes the project's trust entry in the tool; the harness cannot. If verification fails and cannot be fixed, roll back the install or upgrade with SOP-05.

## Completion checklist

- [ ] `doctor` exits 0.
- [ ] `verify` and `verify --full` exit 0.
- [ ] `.harness/local/` is ignored and nothing under it is tracked.
- [ ] Every agent session was restarted.
- [ ] Each chosen tool is trusted for this project and shows the harness instructions.
- [ ] Each chosen tool lists the six `hx-` skills.
- [ ] If hooks are installed: each was reviewed against the specification, trusted, and seen to fire; no `hook.error` records.
- [ ] All human steps are acknowledged and committed; `doctor` shows none open.
- [ ] Anything that behaved differently from the documentation was written down for `OPEN-QUESTIONS.md`.
