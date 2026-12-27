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
PARALLEL=5               # features being built at once; a reasonable range is 5 to 8. Above 1 = team mode
                         # (batches, harness/roles/leader.md): each feature gets its own git worktree
                         # (.worktrees/<id>, branch harness/<id>); the scripts commit there and fast-forward
                         # your branch on done. 1 = one feature at a time, no commits by the harness.
                         # An older config.sh without this line gets 1.
WORKTREE_SETUP=""        # run once in a new worktree, for example "npm ci" (failures are not attempts)
COMMIT_AS="Harness AI <harness@localhost>"  # PARALLEL > 1: the harness's commits name this as committer,
                         # while the author stays the person (your git user.name / user.email). "" = no change.
MAX_ATTEMPTS=5           # failing test runs (feature.sh check / done) before the feature waits on the user
FEATURE_BUDGET_HOURS=24  # hours after start before the briefing says OVER BUDGET (0 = off)
ACTIVE_MINUTES=30        # harness activity this recent = a session is working; install/uninstall refuse
DOC_STALE_AFTER=5        # doctor warns after this many finished features without a docs change

# Added in 1.4.0: team mode (PARALLEL above 1). An older config.sh without these lines gets the same
# defaults, except TESTS_AT_ONCE (1).
AGENTS_AT_ONCE=12        # helpers the leader runs at the same time. The seats above PARALLEL are for helpers
                         # that only read (scouts, reviewers, security checks), so checks never wait behind
                         # writers. Raise to 16-20 when your API tier and memory allow.
TESTS_AT_ONCE=3          # runs of TEST_COMMAND at the same time across all features; the others wait for a slot.
                         # 3 is for stateless tests. Set 1 if TEST_COMMAND uses a shared database or a fixed
                         # port, or run only that part through feature.sh serial (SERIAL_RESOURCES below).
TEST_WAIT=1800           # seconds a test run waits for a slot, then gives up (not counted as an attempt)
HIGH_RISK=""             # paths that make a task high risk (a stronger model; only low-risk tasks may run beside
                         # it), e.g. "src/auth/ */billing/* *.sql". An entry that starts with a wildcard matches
                         # any letter case; "*/auth/*" does not reach an auth/ folder at the root: list that too
MODEL_LADDER="haiku:medium sonnet:medium sonnet:high opus:high opus:xhigh"   # model:effort rungs, cheapest first.
                         # To override, write your own rungs. Where builders start: START_RUNGS (by position,
                         # below); without it, builders skip haiku and high-risk work skips sonnet too; checkers one above.
                         # e.g. "sonnet:medium sonnet:high opus:high". Then run: bash harness/bin/role.sh subagent --all
DECIDE="user"            # "advisor" = technical questions go to the arbiter, and a task at its attempt limit
                         # moves up a model rung before it waits on you; only security, data, money,
                         # compliance, permissions, business and irreversible questions come to you
DOC_PATHS="*.md docs/"   # what the documentation pass (batch.sh close) may commit: *.ext patterns and folders

# Added in 1.5.0. An older config.sh without these lines gets the same defaults.
MIN_PARALLEL_FANOUT=5    # target minimum of helpers at once for scouting, research or splitting a large feature,
                         # when that many separate units exist (never invent units to reach it)
SHARED_FILES=""          # files and folders (a folder ends in /) that two tasks of one batch may never both
                         # claim, for example "package-lock.json Makefile db/migrations/"
SERIAL_RESOURCES=""      # names of things only one command may use at a time, for example "test-db e2e-lane".
                         # Two tasks of one batch may both need one; their runs queue:
                         # bash harness/bin/feature.sh serial <id> e2e-lane -- <command>
                         # (letters, digits, - and _ only). SHARED from 1.4.0 is still read: its paths count
                         # as SHARED_FILES, its other names as SERIAL_RESOURCES.
SERIAL_WAIT=1800         # seconds such a run waits for its turn, then gives up (not counted as an attempt)
PROFILE=""               # the profile the installer applied (install.sh --profile <name>); "" = none

# Leaner reviews and documentation. An older config.sh without these lines keeps the old behaviour:
# "every_task", "per_task" and "per_batch" (MAX_FIX_ROUNDS is 2 there too).
SECURITY_REVIEW_MODE="high_risk_or_pr"  # high-risk tasks (HIGH_RISK above) get a security review of their own; the
                         # low and medium risk tasks of a batch share one security and one test review, and a
                         # change to documents and styles only needs neither. "every_task" = each task its own
REVIEW_GRANULARITY="final_check"  # team mode: low and medium risk tasks are merged into an integration branch
                         # (.worktrees/_pr) without a code review; before the pull request one reviewer compares
                         # every acceptance criterion with the merged code and tests (batch.sh final), and only
                         # then does your branch move forward. High-risk tasks keep a review of their own.
                         # "risk_based" = one reviewer approves the low and medium risk tasks of a batch together
                         # before they are merged; "per_task" = always one review each
MAX_FIX_ROUNDS=2         # final check: fix rounds per criterion before it waits on you
DOC_PASS_MODE="per_pr"   # the documentation pass runs once, before the pull request (batch.sh close --pr).
                         # "per_batch" = at the close of every batch

# Added in 1.7.0. An older config.sh without these lines keeps the old behaviour (PRE_REVIEW="no").
PRE_REVIEW="yes"         # a reviewer is woken only after the harness ran the mechanical checks itself (0 AI tokens):
                         # bash harness/bin/feature.sh ready <id> runs PRE_REVIEW_COMMAND and the approved checks
                         # and writes harness/progress/diffsum_<id>.md; feature.sh review refuses without it.
PRE_REVIEW_COMMAND=""    # lint, typecheck and other static checks, e.g. "pnpm lint && pnpm typecheck"
QUICK_TEST_COMMAND=""    # optional fast tests for feature.sh check while building, e.g. "pnpm vitest related $HX_CHANGED"
                         # ($HX_CHANGED: the changed files). done and close --pr always run the full TEST_COMMAND.

# Added in 1.8.1. An older config.sh without these lines keeps the old behaviour (START_RUNGS="", LOW_STEPUP_AFTER=0).
START_RUNGS="low=1 medium=2 high=4"  # where builders start on MODEL_LADDER, by position (1 = cheapest), so any AI
                         # tool's ladder works whatever its models are called. Low risk (copy, styles, simple UI
                         # wiring) starts on the cheapest rung; checkers stay one rung above medium. "" = the
                         # 1.8.0 rule by model name (builders skip haiku, high risk skips sonnet too).
LOW_STEPUP_AFTER=2       # a low-risk task started below the medium rung moves up one rung after this many failed
                         # test runs, whatever DECIDE says (0 = off: it waits on you at MAX_ATTEMPTS as before)

# Added in 1.9.0. Empty, or a config.sh without this line: nothing runs.
HYGIENE_CMD=""           # optional report on unused and copied code, 0 AI tokens, e.g. for Node, with the tools installed:
                         # "npx --no -- knip --reporter compact; npx --no -- jscpd src". feature.sh ready puts what it
                         # prints in diffsum_<id>.md and batch.sh final prints it. It never refuses a feature (for that:
                         # PRE_REVIEW_COMMAND); it must only print, not change files.
