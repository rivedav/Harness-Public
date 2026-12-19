# Docs index

Read this first, then open only the document you need.

| Document | What it holds | Read it when |
|---|---|---|
| `architecture.md` | How the project is built: stack, folder layout, parts, data flow, boundaries | Before changing structure or adding a module |
| `infrastructure.md` | Environments, services, env variable names, CI, deploy, backups | Before touching config, deploy or an external service |
| `design.md` | Users, flows, screens, interface rules, public API | Before changing what users or other programs see |
| `domain.md` | Business rules and terms the AI must not invent | Before any rule about money, policy, wording or data |
| `conventions.md` | Rules this project follows that a reader could not guess from the code | Before writing code |
| `verification.md` | What "done" means and how to prove it | Before saying a feature is finished |
| `escalation.md` | When to stop and ask the user | When unsure, stuck, or about to do something irreversible |
| `requirements.md` | What the system does, one line per finished feature | Before adding a feature that may already exist |
| `specs/` | One spec per larger feature | When starting or reviewing that feature |
| `../memory/decisions.md` | Decisions already made, with reasons, and the user's answers | Before proposing a change of approach |
| `../memory/catalog-global.md` | Requirements other projects found every app needs | At the Kickoff of a new project |
| `../memory/retired.md` | Lessons removed by `curate.sh`, with the reason | Before re-adding an old lesson |
| `../memory/lessons.md` | Lessons learned in this project | Shown by `init.sh`; search with `bash harness/bin/recall.sh <word>` |

When you add a document to `harness/docs/`, add a row here (`bash harness/bin/doctor.sh` checks).
