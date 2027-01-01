# Architecture Decision Records

Short, dated records of load-bearing decisions about how VantageLedger's
important workflows stay durable, correct, and operable. The form is
deliberately lightweight: context, the decision, and its consequences.

| ADR | Title | Status |
|-----|-------|--------|
| [0001](0001-market-data-freshness.md) | Market-data sync: lanes, retries, and durable runs | Accepted |
| [0002](0002-indicator-projection.md) | Indicator snapshots as a derived projection | Accepted |
| [0003](0003-arena-execution-settlement.md) | Arena execution and settlement semantics | Accepted |
| [0004](0004-stripe-webhook-ordering.md) | Stripe webhook ordering and deploy gating | Accepted |
| [0005](0005-claude-arena-decisions.md) | Claude arena agents decide before the engine runs | Accepted |
| [0006](0006-indicator-definitions.md) | One indicator definition with named outputs | Accepted |
| [0007](0007-arena-excludes-fx-pairs.md) | The Arena does not trade FX pairs | Accepted |
| [0008](0008-funnel-events.md) | Funnel events are sent by the server, behind consent stored on the user | Accepted |
| [0009](0009-stored-bars-follow-the-source.md) | Stored bars follow the price source | Accepted |
| [0010](0010-fetch-yahoo-prices-from-ruby.md) | Fetch Yahoo prices from Ruby | Accepted |
| [0011](0011-feature-flags.md) | Feature flags with Flipper | Accepted |
| [0012](0012-nightly-sync-schedule.md) | Nightly sync schedule and the morning catch-up | Accepted |
| [0013](0013-arena-backtest-engine.md) | Arena backtests replay the live rules in memory | Accepted |
| [0014](0014-entitlement.md) | The chart is open to everyone, and plan rules live in `Entitlement` | Accepted |
| [0015](0015-arena-quotes.md) | One Arena quote, carried and never zeroed | Accepted |
| [0016](0016-cash-takeovers.md) | A cash takeover pays Arena holders the deal price | Accepted |
| [0017](0017-stale-holdings-exit.md) | A stale holding is sold at its last close, and a frozen bar can't be bought | Accepted |
| [0018](0018-vendored-js-umd-builds.md) | Front-end libraries are vendored as self-contained builds | Accepted |
| [0019](0019-arena-benchmark.md) | The Arena is scored against the S&P 500, held through SPY | Accepted |
| [0020](0020-arena-rules.md) | A user's strategy is a rulebook, and its backtest shows what luck did | Accepted |
| [0021](0021-arena-offer.md) | The first Arena agent is free, and Pro sells more agents and trade emails | Accepted |
| [0022](0022-funds-traded-by-name.md) | Some funds trade in the Arena only by name | Accepted |
| [0023](0023-closed-markets.md) | The Arena trades an asset only on a day it has a price | Accepted |
| [0024](0024-holdings-follow-the-bars.md) | An Arena holding follows the stored bars | Accepted |
| [0025](0025-exit-limits.md) | A user's rules can sell at a loss or a gain, and wait before buying back | Accepted |
| [0026](0026-live-quotes.md) | Live quotes are for display, and fetched only for a page somebody looks at | Accepted |
| [0027](0027-one-click-unsubscribe.md) | Recurring emails stop without signing in | Accepted |
| [0028](0028-random-dates.md) | A test on one asset is compared with its own trades on random dates | Accepted |
| [0029](0029-arena-current-values.md) | The Arena shows current values, and trades and scores on daily closes | Accepted |
| [0030](0030-price-alerts.md) | Price alerts are checked every five minutes and go off once | Accepted |
| [0031](0031-watchlist-moves.md) | Big moves on a watchlist are emailed once a day | Accepted |
| [0032](0032-alerts-during-the-session.md) | An indicator alert can also be checked during the session | Accepted |
| [0033](0033-notifications-on-devices.md) | Alerts also reach phones and computers as notifications | Accepted |
| [0034](0034-instruments-that-move-alike.md) | Instrument pages list what moved alike over a year | Accepted |
| [0035](0035-ai-assistants.md) | AI assistants connect through an MCP server, by signing in or with a token | Accepted |
| [0036](0036-picks-from-an-ai-assistant.md) | A user's AI assistant can pick what an Arena agent holds | Accepted |
| [0037](0037-restored-backups.md) | A backup counts once it has been restored | Accepted |
| [0038](0038-scripts-need-the-pages-nonce.md) | The content security policy is enforced, with a new nonce for each page | Accepted |
| [0039](0039-welcome-emails.md) | New members get four emails in their first two weeks, each once at most | Accepted |
| [0040](0040-fixed-mixes.md) | A fixed mix holds set percentages, and trades in part to go back to them | Accepted |
| [0041](0041-rotations.md) | A rotation holds what rose the most, and chooses again from the day it started | Accepted |
| [0042](0042-charts-in-the-conversation.md) | A chart in the assistant's conversation | Accepted |
| [0043](0043-backups-elsewhere.md) | A copy of each backup leaves the machine, and a new machine has its steps written | Accepted |
| [0044](0044-renewal-notices.md) | A member is told by email before their yearly plan renews | Accepted |
| [0045](0045-what-happened-next.md) | What followed a move is set beside what followed any day, one case per episode | Accepted |
| [0053](0053-famous-patterns-since.md) | Each famous pattern is split at the year it was published, with fixed words for what is left | Accepted |
| [0057](0057-then-and-now.md) | Two stretches laid over each other are counted against every month, by spells | Accepted |
| [0058](0058-after-an-ipo.md) | After an IPO: a checked list of first days, every return from the first close | Accepted |
| [0060](0060-stock-picks-race.md) | Published stock lists race from the year's start, beside rules and Claude, with the same draw of random lists all year | Accepted |
| [0063](0063-wars-and-attacks.md) | Wars and attacks: the events two sets of data name, each from the last close before the news | Accepted |
| [0065](0065-joining-the-sp-500.md) | The S&P 500's members in one file, and each company it chose beside the members already in | Accepted |
| [0066](0066-since-the-book.md) | Famous strategies are cut in two on the month the text that gave their rule came out | Accepted |
| [0067](0067-fed-rate-cycles.md) | Fed rate cycles: every change since 1994 in FedMeetings, each turn from the close of its decision day | Accepted |
| [0068](0068-watched-instruments.md) | A rule can read another instrument, at its last close known on the day | Accepted |
| [0069](0069-contests-between-friends.md) | Stock-picking contests between friends: no account, signed links for the players and the organiser, deleted 90 days after the last day | Accepted |
| [0070](0070-share-pictures.md) | Share pictures: drawn on the first request, one at a time, kept in a bounded table | Accepted |
| [0071](0071-ai-stock-picks.md) | The stock lists AIs gave the press, each from the first close after its article, beside the S&P 500 and the Nasdaq 100 | Accepted |
| [0072](0072-stock-market-holidays.md) | Stock market holidays: the published calendars ahead, the rules of each closing day behind | Accepted |
