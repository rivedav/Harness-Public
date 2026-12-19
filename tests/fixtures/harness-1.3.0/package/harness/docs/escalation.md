# When to stop and ask the user

Stop, ask, and record the question with `bash harness/bin/feature.sh ask <id> "question"`
(the feature then waits; nothing else on it is done until `feature.sh answer` records the reply)
when any of these is true:

1. **Destructive or irreversible:** deleting data, a database migration that drops or rewrites
   data, `git reset --hard`, force-push, changing history, or anything a backup would be needed for.
2. **Secrets and access:** a credential, key or token is needed, or permissions/roles change.
3. **Money, legal, compliance:** payments, prices, contracts, personal data, regulated rules.
4. **Unclear requirement:** the criteria can be read two ways, or a business rule is missing
   from `domain.md`. Never invent it.
5. **Scope change:** the work needs something outside the feature's criteria, a new service or
   dependency, or a change to `architecture.md` boundaries.
6. **Stuck:** the harness escalated it (attempt limit or the same failure three times), a second
   REJECT, or the briefing says OVER BUDGET.
7. **Conflict:** an instruction contradicts `conventions.md`, a decision in `memory/decisions.md`,
   or a lesson.

How to ask: one question, the options you see, and your recommendation. Then stop.

(Add project-specific cases below. This file belongs to the project; an upgrade does not change it.)
