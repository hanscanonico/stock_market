# 0056 — A test says how many versions of it were tried, and what luck gives the best of that many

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

## Consequences

- The count can grow on a page that has been shared, and drop when a running test fails.
- A member who tests very different ideas on one asset sees them counted as versions of one.
- Settings stored by older code can differ from those the form writes today for the same rules; such a pair counts
  as two versions.
- A rule that ever reads the order of the buy or sell conditions must take them out of `Versions::UNORDERED`.
