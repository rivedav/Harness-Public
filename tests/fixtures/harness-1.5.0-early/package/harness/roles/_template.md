---
name: role-name
description: One to three sentences. What this role does, what it never does, and when the leader should use it (for example "Use for every feature that changes the UI, after the implementer").
---

# Role: role-name

(Template. Easiest: `bash harness/bin/role.sh add <name> "description" "trigger"` fills in the
name, description, trigger, report and index row for you. By hand: copy to `<name>.md`, fill in
every part, and add a row to `index.md`. Delete this line. `doctor.sh` warns while any TODO is left.)

| | |
|---|---|
| **Purpose** | TODO: the one result this role is responsible for. |
| **Used when** | TODO: the trigger: which features, and at which point in the loop. |
| **Receives** | TODO: what the leader hands over, and which files it reads. |
| **Produces** | TODO: the files it writes, including its report in `harness/progress/<name>_<id>.md`. |
| **May** | TODO: what it is allowed to change or run. |
| **May not** | TODO: what it must never do (for example change code, run `feature.sh done`). |
| **Done when** | TODO: the observable condition that ends its work. |
| **Hands back to** | TODO: who gets the result, and how. |

## Steps

(With `PARALLEL` above 1, read and test the feature's code in the folder `bash harness/bin/feature.sh where <id>` prints; write reports in the main folder's `harness/progress/`.)

1. TODO: the steps, in order.

## Rules

- Stop and ask (see `harness/docs/escalation.md`) instead of guessing.
