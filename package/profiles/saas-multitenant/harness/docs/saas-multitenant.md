# Multi-tenant guardrails

Rules for an app where several customers (tenants) share one system. Each is written so that a
reviewer can check it with the code or a test. The security reviewer names them by number. Where
this project decided otherwise, write it under "Decisions of this project"; only the user may relax a rule.

## T. Tenant segregation

- **T1** Every table with customer data has a tenant column that may not be empty, and row-level
  security (or the database's equivalent) is on, and applies to the role the app connects with.
- **T2** The tenant comes from the verified session on the server, never from a body, header, URL or
  cookie alone. An id from outside is checked against the user's memberships.
- **T3** Every entry point that takes a tenant id or a record id has a test in which a user of another
  tenant is refused and learns nothing (not even that the record exists).
- **T4** Unique keys, foreign keys and lookups include the tenant, so records of two tenants cannot be linked.
- **T5** Jobs, webhooks, imports, exports, search, files, caches and live channels carry the tenant and
  check it. Cache keys start with tenant and user.
- **T6** Code that goes around row-level security (service keys, owner or definer functions) is
  listed in `architecture.md`, runs only on the server, and checks the tenant itself.

## A. Sign-in and sessions

- **A1** Passwords, codes and tokens are stored only as hashes made for that purpose; reset and
  invitation links work once and expire.
- **A2** Two-factor sign-in is available, and required for roles that manage users, money or
  settings. Changing or resetting it asks for a fresh sign-in and is logged.
- **A3** Sign-in, recovery, code entry and paid outside services have limits on the server.
- **A4** Session cookies are HttpOnly, Secure and SameSite. A removed user or role loses access at once, on every device.
- **A5** Sign-out, a change of user or a change of tenant clears cached data and closes live channels.

## P. Roles and permissions

- **P1** There is one list of permissions. Code asks for a permission, not for a role's name.
- **P2** Every read and write is checked on the server; hiding a button is not a check. Unknown means refused.
- **P3** Nobody can give themselves or others more than they have; the last owner of a tenant cannot be removed.
- **P4** A test for each changed action shows that a user without the permission is refused.

## M. Money and ledger

- **M1** Amounts are whole minor units or exact decimals with a currency, never floating point. The server calculates them.
- **M2** Ledger entries are only added. A correction is a new entry; debits equal credits; closed periods refuse entries.
- **M3** Each action that moves money carries an idempotency key and runs in one transaction; a repeat changes nothing.
- **M4** Payment webhooks: signature checked, event id stored once, late and out-of-order events
  handled, an event that could not be applied raises an alert.
- **M5** Refunds, payouts and changes to bank details need their own permission and wait for the server's answer.

## L. Audit trail

- **L1** Changes to data, permissions, settings and money, and also exports, refusals and failed sign-ins, write an audit
  record: who, tenant, when, request, what, before and after.
- **L2** The app can add audit records, not change or delete them; tampering can be detected.
- **L3** The change and its audit record are saved together or not at all. No secrets in it, and only the personal data it needs.

## S. Secrets and outside input

- **S1** No secret is in the code, the git history, logs, error messages or anything sent to the browser.
- **S2** Keys differ per environment, have the least rights they need, and can be replaced without a new release.
- **S3** Input is checked on the server against a schema; queries take parameters; an address given by
  a user cannot reach the internal network; uploads have a type and size limit.
- **S4** Errors shown to users say nothing about other tenants or the inside of the system.

## High-risk paths

`HIGH_RISK` in `harness/config.sh` lists the files that make a task high risk: it then gets a security
review and a code review of its own, while low- and medium-risk tasks of a batch may share one. With
`REVIEW_GRANULARITY="final_check"` those other tasks get no code review of their own at all: one final
check compares their criteria with the code before the pull request, and it does not look at security.
Add this project's own
folders: the one of its payment provider, or one whose name the general patterns do not know.

## Decisions of this project

| Date | Rule | What was decided, and by whom |
|---|---|---|
| | | |
