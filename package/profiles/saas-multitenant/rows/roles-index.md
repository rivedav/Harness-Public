| Role | File | What it does (its description) | When the leader uses it (trigger) | May it mark a feature done? |
|---|---|---|---|---|
| security-reviewer | `security-reviewer.md` | Checks a feature against the multi-tenant guardrails: tenant segregation, sign-in and 2FA, permissions, money, audit trail, secrets; never changes code or accepts a risk | Every high-risk feature on its own; the others as `batch.sh review` or `feature.sh roles <id>` says (`required: always`), once `impl_<id>.md` exists | No |
