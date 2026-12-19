# Roles index

The roles are the harness's sub-agents. The leader reads this table and hands work to a role
when its trigger matches. Open a role's file only when you are about to act in that role.

| Role | File | What it does (its description) | When the leader uses it (trigger) | May it mark a feature done? |
|---|---|---|---|---|
| leader | `leader.md` | Runs the session and the feature loop; plans, delegates, asks the user, finishes with `feature.sh`; never writes the feature's code | Always: every session starts here | Yes, through `feature.sh done` |
| implementer | `implementer.md` | Implements one feature: tests first, minimum code, updated docs, report in `impl_<id>.md` | Every feature, after `feature.sh start` | No |
| reviewer | `reviewer.md` | Checks one feature independently: runs tests, checks criteria and docs, records APPROVE or REJECT; never fixes code | Every feature, once `impl_<id>.md` exists | No (records the verdict) |
| arbiter | `arbiter.md` | Settles one technical dispute between agents with a ruling A, B or ESCALATE and evidence; never changes code, never decides business rules or risks | Only when `feature.sh arbitrate` opened `progress/dispute_<id>.md` | No (`feature.sh ruling` records it) |
| scout | `scout.md` | Reads one ready feature before it is built and reports which files and shared resources it will touch, its risk and size, and any missing business rule; never changes anything | Team mode (PARALLEL above 1): each feature `batch.sh scouts` lists, before `batch.sh plan` | No |
| documenter | `documenter.md` | Runs the documentation pass once per batch: makes the document changes the tasks left to it and checks them against the merged code; changes documents only | Team mode: when no task of the open batch is in progress, before `batch.sh close` | No (`batch.sh close` commits its documents) |

## What every role file must have

1. Front matter with `name:` (the file name without `.md`) and `description:`, one to three
   sentences that say **what the role does, what it never does, and when to use it**. Tools that
   register sub-agents choose them by this text, so write it for a reader who sees nothing else.
2. A card table: Purpose, Used when, Receives, Produces, May, May not, Done when, Hands back to.
3. Steps, and Rules.

`bash harness/bin/doctor.sh` reports a role file without a `name:` or `description:`, or one
missing from this table. Start a new role from `_template.md`.

## Adding a role (a new sub-agent)

Easiest: ask the AI ("Add a <job> agent that ... for features that ..."); it follows
`harness/skills/add-role/SKILL.md`. By hand:

1. `bash harness/bin/role.sh add <name> "<description>" "<trigger>" [--skill <skill>]`. It writes
   the role file, its row in this table, the skill skeleton and (in Claude Code) the sub-agent
   file, and refuses bad input.
2. Replace every TODO in the files it lists.
3. `bash harness/bin/doctor.sh` shows no warning for it. Nothing else is needed: the leader
   follows this table.

If the AI tool can run sub-agents, the leader starts one per role and gives it only the role file
and the feature. If it cannot, the same AI follows each role file in turn.

In Claude Code, `role.sh add` also registers the role as a native sub-agent. For other tools,
register it in the tool's own folder with
the **same name and description** as the role file, and instructions that say only "Read and
follow harness/roles/<name>.md". Claude Code: `.claude/agents/<name>.md` with front matter
`name:` and `description:`. Codex: `.codex/agents/<name>.toml` (format UNVERIFIED; check the
Codex docs). Keep the role's content here, in one place.
