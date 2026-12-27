# Specs

One file per feature that needs more than its criteria: `specs/F003.md`. Write it before the
implementer starts, keep it short, and name it in the docs record:
`bash harness/bin/feature.sh docs F003 updated "specs/F003 architecture"`.

Suggested sections: Goal, Requirements (the criteria), Design (approach, data, screens, API),
Out of scope, Open questions, Doc impact.

**Pre-scoped (team mode, 1.8.1):** a spec that also holds the scout's lines needs no scout, which
saves one agent round. `batch.sh plan` reads them from the spec; `batch.sh check` still checks the fence.

    Risk: low — copy and styles only        (no Risk line: medium)
    Touches:
    - src/pages/pricing.tsx
    Reuse:
    - src/components/PriceCard.tsx — call it; the plan name is a prop
    Questions: none
