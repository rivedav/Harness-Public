# Skill index

A routing table. Read only this table; open a skill's `SKILL.md` only when your current task
matches its trigger. Do not paste skills into `AGENTS.md`.

| Skill | Scope | When to use (trigger) | Path |
|---|---|---|---|
| add-role | project | The user asks to add an agent, sub-agent, role or specialist with a specific job | `harness/skills/add-role/SKILL.md` |

Add a row when you add a skill:

- Project skills live in `harness/skills/<name>/SKILL.md`.
- Global skills are copied into `harness/skills/global/<name>/SKILL.md` by the main harness
  `sync`; do not edit them here.
