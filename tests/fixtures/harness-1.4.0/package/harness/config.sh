# harness/config.sh — the one place for this project's settings. Edit this file only.
# Read by init.sh, feature.sh and the hooks.

TEST_COMMAND=""          # e.g. "npm test", "pytest -q", "go test ./...", "dotnet test"
LINT_COMMAND=""          # optional; for people and roles to read, not run automatically
BUILD_COMMAND=""         # optional; same

KNOWN_RED="no"           # "yes" = tests were already failing when the harness was installed.
                         # While "yes": init.sh warns instead of failing, the stop hook does not
                         # block, and finished features are marked UNVERIFIED. Set back to "no"
                         # as soon as the project is green.

REQUIRE_REVIEW="yes"     # "yes" = a feature cannot be marked done until the reviewer records APPROVE
                         # with feature.sh review. "no" lets small tasks skip the reviewer.

STOP_HOOK_MAX_BLOCKS=3   # the stop hook lets the turn end after this many blocks in a row
BRIEF_LESSONS=15         # how many recent lessons init.sh prints

# Folders the secrets guard lets an AI delete recursively (build and cache output only).
SAFE_DELETE_DIRS="node_modules dist build out coverage target .next .turbo .cache __pycache__ .pytest_cache tmp"

# Added in 1.2.0. An older config.sh without these lines gets the same defaults.
REQUIRE_DOCS="yes"       # "yes" = done needs a docs record (feature.sh docs <id> updated|none ...)
REQUIRE_ROLES="yes"      # "yes" = done needs a roles record and a PASS report from each required added role
LOCK_WAIT=60             # seconds an agent waits while another agent changes the harness state
ARBITER="yes"            # "yes" = a technical dispute between agents goes to the arbiter first, then to you
ARBITER_MODEL="opus"     # arbiter sub-agent model (Claude Code): sonnet, opus, haiku, fable, inherit or a claude-* id
ARBITER_EFFORT=""        # optional: low, medium, high, xhigh, max (available levels depend on the model)
MAX_ARBITRATIONS=2       # arbitrations per feature; after that every dispute goes to you
PARALLEL=1               # features in progress at once. Above 1 = team mode (batches, harness/roles/leader.md): each gets its own git worktree
                         # (.worktrees/<id>, branch harness/<id>); the scripts commit there and fast-forward
                         # your branch on done. 1 = one feature at a time, no commits by the harness.
WORKTREE_SETUP=""        # run once in a new worktree, for example "npm ci" (failures are not attempts)
COMMIT_AS="Harness AI <harness@localhost>"  # PARALLEL > 1: the harness's commits name this as committer,
                         # while the author stays the person (your git user.name / user.email). "" = no change.
MAX_ATTEMPTS=5           # failing test runs (feature.sh check / done) before the feature waits on the user
FEATURE_BUDGET_HOURS=24  # hours after start before the briefing says OVER BUDGET (0 = off)
ACTIVE_MINUTES=30        # harness activity this recent = a session is working; install/uninstall refuse
DOC_STALE_AFTER=5        # doctor warns after this many finished features without a docs change

# Added in 1.4.0: team mode (PARALLEL above 1). An older config.sh without these lines gets the same defaults.
AGENTS_AT_ONCE=5         # helpers (scouts, builders, checkers) the leader runs at the same time
TESTS_AT_ONCE=1          # runs of TEST_COMMAND at the same time across all features; the others wait for a slot
TEST_WAIT=1800           # seconds a test run waits for a slot, then gives up (not counted as an attempt)
SHARED=""                # files, folders (ending in /) and resource names that two tasks of one batch may
                         # never both claim, for example "package-lock.json db/migrations/ test-db e2e-lane"
HIGH_RISK=""             # paths that make a task high risk (it runs alone, on a stronger model), e.g. "src/auth/"
MODEL_LADDER="haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh"   # model:effort rungs, cheapest first
DECIDE="user"            # "advisor" = technical questions go to the arbiter, and a task at its attempt limit
                         # moves up a model rung before it waits on you; only security, data, money,
                         # compliance, permissions, business and irreversible questions come to you
DOC_PATHS="*.md docs/"   # what the documentation pass (batch.sh close) may commit: *.ext patterns and folders
