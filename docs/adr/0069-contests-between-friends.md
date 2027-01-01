# 0069 — A contest between friends is one link, five picks each, no account

- Status: Accepted
- Date: 2027-01-01

## Context

People already run stock-picking contests with friends or colleagues in a spreadsheet, and the spreadsheet is the hard
part. `/stock-picking-contest` runs one: a name, a length and a first day, one link to send, five US stocks or funds a
player, a ranking to the end beside three lines that always play. It is free, needs no account and has no prize, no
fee and no bet. It is not a portfolio: nobody enters amounts, trades or holdings.

## Decision

- **Two tables.** `contests`: name, length in months (1, 3 or 12), first and last day, two secrets, and the asset ids of
  the monkey and Claude once drawn. `contest_players`: a nickname and five asset ids. Ids, not symbols, so that a share
  that changes its symbol (`config/symbols/successors.yml`) stays in; never a price.
- **Three links, each the account of whoever has it.** The join link, the player's own link and the organiser's are
  `generates_token_for` tokens signed with a random secret of their row (as ADR 0049), passed as `?token=`, which the logs
  and Sentry filter. The two contest tokens have different purposes, so one never opens the other's page. A made-up
  token, a deleted contest and the wrong kind of link get one page, with a 404. Forwarding the join link lets someone
  join; forwarding the organiser's link gives its powers away. The organiser can replace either: the old one then opens
  the "gone" page, and players reach the ranking through their own link, which shows it. A player who loses their link
  asks the organiser to remove them, and joins again before the start.
- **The pages behind those links are private, decided by the address.** `PrivatePath` lists the paths whose token
  stands for an account: a contest's, and also the letters' page (ADR 0049) and the emails' confirmation, stop and
  unsubscribe links. Every answer on one, a 404, 429 or 500 from `ErrorsController` included, sends `no-store` and
  `X-Robots-Tag: noindex`; the layout then loads neither PostHog nor Sentry nor Google Analytics nor the language bar,
  asks for a `strict-origin` referrer, turns Turbo off (no cached copy to bring back) and shows a general share card.
  Sentry's reports cut such an address to its first segment. Names, nicknames and picks are filtered from the logs and
  from the records' descriptions. Titles never hold the contest's name or
  a nickname. The public page that explains and starts one is indexed, in the sitemap and in `llms.txt`.
- **Picks stay hidden until the lock, at New York's open on the first day** (`NewYorkSession#opens_at`, in New York's
  zone, so a clock change is no matter). Before it, every page lists nicknames only; a player sees their own five. The
  first day is a session: the one offered leaves at least 12 hours to send the link, and any of the next ten can be
  chosen up to an hour before its open, so a weekend, a holiday or a few minutes before the open never lock a contest
  at once. Nobody joins after the lock. With nobody at the lock, the contest is over and can be played again; one player
  alone plays against the three lines.
- **The last day** is the last session before the same date one, three or twelve months later.
- **Results come from stored closes** (`Contests::ResultsService`): each line holds its five in equal parts from the
  first day's close, or the last one up to a week before it, to the last close up to each day. Stored closes are
  adjusted for splits and dividends (ADR 0009), so both are counted as on the rest of the site, and a correction
  restates the ranking. A company bought for cash counts at the deal's price from its closing day (ADR 0016). A share
  that stops trading counts at its last close, marked in the ranking. A share with no close to start from leaves its
  line without a figure, at the bottom. The cache key is the assets' last syncs, so a contest is worked out once a close: for 30
  players over a year (155 assets, 40,000 closes), about 150 ms, then 8 ms a read from the cache.
- **Three lines always play.** The S&P 500 is SPY, with its dividends, like the picks (the index of the stock picks
  race). The monkey draws five of the US stocks the Arena's monkeys draw from on the first day (ADR 0046), with the
  contest's id as the seed. Claude plays with the US stocks and funds that the house's one-month Claude Opus agent
  held at the last close before the first day, from whichever of its rounds was open then, in equal parts however many,
  then leaves them alone: it decided them before the players locked, and a contest that starts with a new round plays
  the round before's holdings, not its first buys. It leaves out indexes, coins and other currencies, and with none
  left it sits out, saying so. A contest starting on January 4, 2027 gets CHTR, FTNT, PANW, SHOP and WDC, the December
  round's holdings at the close of December 31 in production. `Contests::LineupJob` draws both after the Arena's daily
  run for that close. Members' agents never play.
- **Limits.** 30 players, counted under the contest's row lock so two joins at once can't make 31. Nicknames (20
  characters) and names (40) are one line of plain text without anything that looks like a link, without control
  characters, and escaped everywhere; a nickname can't be a house line's. The organiser renames the contest or a player
  and removes a player; a player leaves. A network may start 5 contests an hour. Through each link it may join 120 times
  an hour and make 120 other changes, so a class behind one address can join, mistype and edit, with 1,000 an hour
  over all its links. `SignupBotTrap`'s hidden field answers a bot as a person and keeps nothing; its timer holds back
  a contest started too fast, with the form as typed and a word to send it again, and skips a join, whose link is proof
  enough. "Play again" makes one new contest, under the old one's lock: the first to ask gets its organiser's link, the
  others its link to join.
- **Deleted 90 days after the last day** by `Maintenance::RetentionJob`, players through the foreign key. The privacy
  page says so.
- **Luck is said as large as the ranking.** `config/contest_luck.yml` holds, for one to 30 players and each length, the
  chance that at least one of them, drawing five US stocks at random, beats SPY. It was worked out from the month-end
  closes of the US stocks this site follows (in dollars, without a dot in the symbol) and SPY, over every window
  starting at a month's end from December 2015 to November 2026, drawing 4,000 times a window. Companies that have
  disappeared are missing, which flatters the draws a little. Over a year, one player beats SPY in 52% of windows
  (51.9%), and one of eight in 99% (99.1%), checked again on production closes on January 1, 2027, with the seed 179.
- **Two funnel events**, `contest_started` (length) and `contest_joined` (number of players), sent as nobody, with no
  account tied to them even for a member, when the browser (or a member's account) accepted analytics (ADR 0008).
- **No feature flag**: nothing else changes, and the links are few.

## Consequences

- A contest's data is readable by anyone with its link, in the clear, as the game needs. Nothing in it identifies
  anybody beyond a nickname chosen for friends.
- The figures in `config/contest_luck.yml` date from November 2026; recompute them the same way to refresh them.
- A share whose closes are restated moves the ranking, which is right and may surprise a player.
