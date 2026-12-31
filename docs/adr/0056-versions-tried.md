# 0056 — A test says how many versions of it were tried, and can keep its last years for the end

- Status: Accepted
- Date: 2026-12-31

## Context

Change a number, test again, keep the best: the form makes it easy, and an AI assistant can try ten versions in a
minute. The pages warned that "the best one is partly lucky" without saying how lucky, or that it was the twelfth
try. ADR 0028 gives a test on one asset the share of random dates it beat; the chance of beating that many by luck
grows with the number of tries.

## Decision

- **A version is one set of rules a member tested on the same assets over years that overlap.** The rules are the
  strategy, its rounds and its settings, kept as a digest in `rules_key`. The same rules over other dates (a run
  again on newer prices, another start) are one version. So are the same rules with and without trading costs, the
  same list of assets in another order (lists are stored sorted, `Recipe.chosen_symbols`, and so is
  `traded_symbols`), and the same buy or sell conditions in another order: the engine buys while every buy rule
  holds and sells once any sell rule does, so their order changes no trade. The digest leaves out what
  `StrategyRegistry.tunable_settings` leaves out: `frictionless` and the old `universe_category`. It is not the
  fingerprint, which stays as it was.
- **Every version counts, those made after the test too.** The test shown is the one its author picked, and the
  picking happens when it is shared, not when it was run. An author who tries ten more versions, then sends the
  first one, picked it from eleven: counting only the tests made before it would call it a first try. So a page can
  say more versions than it did the day it was run, and the sentence says "this is one of N versions you
  tested" rather than "your Nth".
- **Counted:** finished tests and those still running. **Not counted:** tests that failed or stalled (no result to
  pick from); the runs of the settings check (`Arena::SettingsCheck`), which nobody picks from and which are not
  tests; the ready-made tests, which belong to nobody. Members can't delete a test: a test goes only with the
  account. A visitor without an account runs no test.
- **Luck: `1 - (1 - p) ** versions`.** Without skill, a test's rank among its 1,000 random dates is even odds, so
  the chance that luck alone does as well is `p = (k + 1) / 1,001`, where `k` draws did at least as well: beating
  all of them is one chance in 1,001, never none. The page prints the share beaten rounded down, so `p` is never less than
  `1 - share printed / 100`: a reader who redoes the sum from the page never finds more than the page says. The
  chance is rounded up, to the tenth of a point under 1%, and reads "almost always" once that gives 100%. For
  independent versions it is exact; it reads "up to" because versions look alike and are lucky together, so the
  real chance is lower.
- **Only for a result worth checking:** a test with random dates (ADR 0028) that beat half of them at least, the
  page's "rare" and "common" verdicts. A test that random dates matched or beat gets no such sentence, and neither
  does a test without random dates (rounds, several assets, always invested, under five trades).
- **Where:** in the "Skill or luck?" block, and in place of the general warning under the comparison with the test
  it was changed from; without random dates the comparison gives the count and the warning. Whoever was sent the
  link reads it too ("one of N versions its author tested"): it's the first thing a careful reader wants to know. The
  name of a test stays private. Assistants get the same sentence, from the same helper, as `versions_tried` in
  `run_backtest`, `get_backtest` and `compare_backtests` (ADR 0035), with the count alone while a test runs;
  `compare_backtests` reads those of all its tests in one query.
- **One indexed query** on `(user_id, traded_symbols)`, for one test or for all those `compare_backtests` reads. On
  a copy of the development database with 5,000 tests of one member, 1,000 of them on one asset, one test's count
  took 7 ms, and five tests' counts 46 ms.

### Years kept for the end

- **A box in the form keeps the last 3 years for the end.** The test stops 3 years before the end asked for
  (`ends_on`), and `kept_until` holds that end. The start stays where it was asked, or 10 years before the end asked
  for. A test must leave a year before the kept ones.
- **A button runs the same rules on the kept years, from the day after the test stopped** (`kept_for` points back).
  It uses the stored settings, not the form, so the rules are exactly those settled. While a run on them has not
  failed, the button gives way to a link to it: once. A failed run brings the button back.
- **Nothing shows the kept years before the button:** the test's own result stops before them, as do its settings
  check, its peers and what assistants read (`years_kept_for_the_end` says which years are kept, no result). The run
  on them is a test of its own, made only by the button, which assistants have no tool for. A copy of the test (the
  "Change it" link) keeps the box ticked and the same end, so a new version keeps the same years. A kept test
  doesn't run through the newest prices, so it never offers the button that runs it again on newer dates. The
  ready-made tests are renewed, never members' tests.
- **Seen is worked out, not stored:** the kept years count as seen once another of the author's finished tests on
  the same assets covered any of their days before the button was pressed. The same assets are the same list
  (`traded_symbols`); without a list, the same category (`universe_category`), every asset being one of its own. That covers a test of the full dates run before, the run of another version's kept years, and
  a test of the full dates run while they wait. A new version that keeps the same years after they were shown is so
  marked at once. The page and assistants say it ("they no longer test these rules on unseen prices"); the button
  still works.
- **Whoever was sent the link** reads that the years were kept, whether the rules have been run on them, and whether
  they were seen first. Only the author reads when (the day of another test is the author's business) and gets the
  links between the kept test and its run: a run's page doesn't lead others to the test that kept it, nor the
  reverse.
- **Plan limits:** the run on the kept years doesn't count against the free plan's 10 tests a day, nor make later
  tests count more: there is at most one per kept test, and that one counted. It still waits for a test already
  running, as every run does. Pro has no daily limit.
- **Versions:** the run on kept years starts the day after the test, so their years don't overlap and it adds no
  version to the test it shows. On its own page it counts the other tests that covered those years: none while
  they were unseen.
- **Fingerprints:** `Backtest.fingerprint_for` is unchanged, so saved tests keep theirs. A kept test and a test of the
  same dates that kept none have the same fingerprint; a rerun is matched on `kept_until` and `kept_for` as well.

## Consequences

- The count can grow on a page that has been shared, and drop when a running test fails.
- A member who tests very different ideas on one asset sees them counted as versions of one.
- Settings stored by older code can differ from those the form writes today for the same rules; such a pair counts
  as two versions.
- A rule that ever reads the order of the buy or sell conditions must take them out of `Versions::UNORDERED`.
- The kept years are those of the end asked for when the test was made: a copy made later keeps the same ones, not
  the newest 3 years.
