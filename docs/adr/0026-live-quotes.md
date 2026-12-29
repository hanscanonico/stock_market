# 0026 — Live quotes are for display, and fetched only for a page somebody looks at

- Status: Accepted
- Date: 2026-12-23

## Context

Every price on the site was a daily close, up to a day old while markets are open. The owner asked for
prices close to real time.

The price source (ADR 0010) also gives current prices. Measured on 2026-12-23 with New York open, through
the app's own client: US shares, ETFs and indexes were 1 to 5 seconds old, coins 7, currencies under a
minute, gold 10 minutes, the VIX and US rates 15. One request takes up to 20 symbols and answers in under
half a second.

That source also feeds the nightly import, which the Arena, the alerts and every statistic depend on. Too
many requests could get the server refused.

## Decision

- **Display only.** A `LiveQuotes::Quote` lives in `Rails.cache` and is never stored as a bar. The alerts,
  the screeners and the statistics still work on daily closes, and so do the Arena's trades and results (ADR 0029
  shows its open rounds at current prices). An instrument page is the exception: its returns, its place in the
  yearly range and the last point of its chart follow the price above them. The chart leaves that point out of a
  comparison and of a period already over. The returns of a comparison stop at the last close both assets share, as its
  chart does. In another currency the returns and the chart stay on the last close, for want of a current rate. They also do on the day of a split, which our closes only learn at night, and the yearly
  range is left out: a share whose previous close differs by more than 15% from our last one is taken to have split.
- **The page asks, the cache answers, a job fetches.** An open page asks our server every 15 seconds. The
  controller renders the last quote from the cache, and asks `RefreshLiveQuotesJob` for one when it is over
  10 seconds old. The native HTTP library stays out of the web process (ADR 0010). With nobody looking,
  the only requests are those of the alerts and watchlists (ADR 0030), of the check below and of the main markets.
- **The main markets are always at hand**: `RefreshMainMarketsJob` asks every five minutes for those of the strip above
  the home page, in both languages. Most visits are the first in half an hour, and the page would open on the last
  closes. That takes one list request, and one for the futures while New York is closed: 12 to 24 an hour.
- **The day's change is measured from the last session's close.** The source's `chartPreviousClose` is two sessions
  old for about one index in three, the S&P 500 included. Its `fulldayPrice` less `fulldayChange` is exact, as
  long as both describe the session: for shares they follow the extended hours, and for coins the last 24 hours.
- **A move of 1% or more is compared with the asset's own past**: "its largest one-day fall since" a date, if that date is
  a month old or more. Over a month of sessions that was 4% of the instruments on most days, and over a quarter on the
  two days when the whole market moved. It waits until the close of the day before is stored, or it would skip that day.
- **A browser that opens a page has its prices asked for at once**, before the page's scripts run: most visits
  are the first in half an hour, and find no quote. Browsers send `Sec-Fetch-Dest: document` for a page.
  The page then asks again every second until they are there. If this first request fails, the page is served
  all the same.
- **An AI assistant's question has its prices asked for too** (ADR 0035). Nothing refreshes its answer, so the tool waits
  for them, up to 2.5 seconds (`Assistant::NewestPrices`), and no longer once the job has given up. An answer that isn't
  about the price doesn't wait. The limits below cover those requests as well.
- **Crawlers never have a price fetched.** They would use up the requests: on December 24 one of them opened a
  hundred instruments in two minutes, with a browser's headers. They are told apart by the name they give
  (`CrawlerDetection`). Those that run a page's scripts get an empty answer, and the page keeps the prices it was
  served with. A script that hides its name isn't told apart: the limits below cover it.
- **A hidden tab doesn't ask**, except an instrument page whose price moves: its tab shows the price instead
  of the title, fetched once a minute for an hour.
- **On instrument pages, in the lists, beside alerts, on comparison pages, above the history of the indexes and of well-known stocks, in
  simulations that run up to today, and in the strip of main markets above the home page.** The strip's six markets take one request, whoever looks. Gold, coins and currencies keep it moving while stock markets are closed.
- **A period under way follows the price in its sentence, not in its tables**: the president in office, the half-year,
  the quarter, the month and its turn, the year-end rally, January and its first sessions, the months before an
  election, and the year of the presidential term and of the last Super Bowl. The tables compare it with finished
  periods, and stay on dated closes. The same goes for the run of rising or falling days, the falls of 10% and 20%, the
  next round number and the year beside its worst fall: their pages say what a close at the price would change.
- **A level that a page names comes with an alert**, filled in for that price or that cross: the next round number, the
  last record, the close that would start or end a fall of 10% or 20%, the next cross of the averages.
- **One table follows the price**: the first of the key figures of the indexes, which puts the record, the run of days
  and the year side by side.
- **Instrument pages convert the price** into the currency chosen in the settings of the chart, otherwise into dollars in
  English and into euros in French, at the rate they name: the current one of the pair, asked for once a minute at most
  and shared by every page, or that of its last daily price.
- **The import comes first.** Live requests stop while a bulk sync runs, for one minute after a failure and
  for 15 minutes once the source refuses us. There are never more than 30 a minute, and lists take 20 of
  them at most. A symbol left out of an answer is no failure: it is left alone for five
  minutes, no longer, as one incomplete answer looks the same as a symbol the source doesn't know.
- **A source that stops answering is reported.** Pages then go back to the closes and alerts wait, without an error.
  `LiveQuotesCheckJob` asks for bitcoin and one US fund every 15 minutes, except during an import, and warns through
  Sentry once three runs in a row get no answer, or a price that stopped during the session.
- **A lane of its own, `quotes`, first in the bulk pool.** A quote is worth nothing after a few seconds, so
  it can't wait behind an import, and a job over 30 seconds old does nothing. At its limit it holds a bulk
  thread for a few seconds a minute.
- **The page says how old a price is.** It shows the time of the price, in the city of its exchange, and
  "Live" only for one under 2 minutes old. Others are "Delayed", or "Market closed". In a list the time is behind that
  word, in a `<time>`: crawlers get current prices of the main markets too, and keep the page for days. The source says that
  futures and currencies trade until midnight on Fridays too: `PriceSources::YahooQuoteAnswer` ends their
  week at 5:30 p.m. in New York. It also starts their Monday on Sunday evening, and a price made then carries Monday's
  date, that of the close it counts in: until midnight in London the source gives currencies the new prices with
  Friday's hours, chart and previous close, and futures the hours of Sunday, a day that neither closes. For a minute or
  two after midnight it can give a currency's trade of 23:59 with the hours of the new day, and the page then shows the
  day before, closed. The short sessions of Paris, Amsterdam, Brussels, Madrid, Frankfurt and Toronto at the end of
  December are known too: the source gives them their usual end. Once the nightly sync has
  stored the session, the daily close takes over again. The key figures below the chart are those of the same
  session as the price, and the chart's caption says that its last point is the current price.
- **A price never goes back in time.** The source answers from several caches, each up to 5 minutes old, so
  a later answer can hold an older price. The newest one is kept, and is forgotten half an hour after the
  last request for it.
- **A closing price is kept until 15 hours after the close**, once it is final: 30 minutes after the close, when the
  delayed exchanges have sent their last ones. Pages opened later that evening start with it instead of the close of the day
  before, for readers without scripts and crawlers too. On some nights most US closes only come with the 10:30 UTC
  catch-up, 14.5 hours after a summer close. Paris and London open again after 15.5 hours, and a new session must not
  start with the chart of the last one. Lists don't date a price from outside the session, so they leave it out if it
  was fetched over half an hour ago, while that trading went on.
- **Five days on request.** The chart of an instrument page can show five days of trading, a price every 15
  minutes. One request brings one asset's, asked only by a page whose reader chose it, and
  `LiveQuotes::WeekBoard` asks for it again after 15 minutes at the earliest.
- **The day and five-day charts are read point by point**, with the pointer, a finger or the arrow keys. The server
  sends each point's place and its text; a hidden range input gives the keyboard and screen readers the same reading.
- **The main markets show their day as a small line**, on the home page and on /markets-today. The day's prices come in
  the same request as the current ones, for 20 symbols too, so they are asked for every 5 minutes at no request more.
  The line keeps the low and the high of every half-hour, and shows once it covers 10 minutes: a rule on the number of
  points would take it away again, because the source's last one can be the current price itself.
- **The movers page adds the whole market's movers** from the opening until the nightly sync has stored the
  session. They come from the source's ready rankings, three requests at most once a minute, and most of
  the companies have no page here. `LiveQuotes::MoversBoard` keeps them.
- **Lists follow their first 40 assets**, every 30 seconds, for two requests at most. A list ranked by the
  day's change or by price keeps the daily closes it is ranked by. The instrument list and the watchlist also carry
  each return over a year, and its line, on to the price they show.
- **The screens still find their matches on the last close.** Under each value they show what the indicator becomes
  at the current price, and say when the match no longer is one. A crossing counts as the level it led to. Only
  indicators that can read a day in progress have such a value (ADR 0032).
- **The Arena's signals page says which tests would trade at the newest prices.** `Arena::SignalsNow` reads the rules
  of each ready-made strategy with the current price as the day's close. Over the 250 sessions before this decision,
  given each day's close, it found 1,471 of the 1,474 trades the tests made, and 3 that they didn't. Supertrend
  and Ichimoku also read the day's high and low so far. Between the morning import and the tests' own run, around
  11:05 UTC, the page reads the close they are about to use: for a coin, the one its quote gives until it is stored
  (ADR 0032). The page of an asset and the page of a test say the same for theirs.
- **The year, the quarter and the month under way count up to the current prices** on `/markets/<year>`,
  `/markets/<year>/q4` and `/markets/<year>/12`: the change since they began up to the last
  close, carried on by the change since. A fund reads too low by its dividend on the day its shares start to trade
  without it, until the night, when its closes are adjusted. A price dated after
  the period is left out, and finished ones keep to closes. Each gets its page after its first session, until when its
  address leads to the year.
- **The header shows one index on the pages that don't open on its price**, the S&P 500 in English and the CAC 40 in
  French. It is on most pages, so all of them together ask the source for it about once a minute. It is a lazy Turbo
  Frame: a page asks for it only where it has room for it, from 1100 px, so a phone makes no request. The date of a
  close is in its title and in hidden text, and in sight during a session, when it would pass for a price of the day.
- **A price that a refresh changes is coloured** for about a second, green for a rise and red for a fall
  (`live_price`, `price_change_controller.js`). Only the price: a whole table of changes would light up. The one it
  replaces must have been fetched two minutes before at most: a last close, or the prices of a tab left out of sight,
  would all change at once, by a move that nobody saw happen.
  On `/us-stocks-in-<currency>`, a price is coloured as its stock moves in dollars, so that an exchange rate alone
  colours nothing, but not when the rate took it the other way.
- **`/cac-40-stocks` and `/sp-500-sectors` carry their returns on to the current prices, in the order of the last
  close.** Prices come after the page, and a new order would move the rows under a reader's eyes. From January 1 to
  the first closes of the year, they stay on the closes: their first column is that of the year that ended.
  Sectors are compared with their index only at prices of the same day. On the day a dividend comes off a price, a
  return lacks it until the close, as only closes are adjusted: both pages say so. `/largest-etfs` follows its
  first 40 funds, like any list, and keeps its sentence on the closes: all 100 would take five requests.
- **`/best-performing-stocks` does the same for the stocks that lead or trail at the last closes**, first those of the
  year so far. The other 700 aren't asked for, so a stock that overtakes them today joins the list after the night.
- **`/us-stocks-in-<currency>` follows the exchange rate and its first 39 stocks**, 40 assets together. A stock at its
  current price is converted at the current rate, and one that stays on its close at the rate of that day.
- **`/sp-500-in-<currency>` carries only its running year on.** The source doesn't quote the index with dividends during
  a session, so that year follows `^GSPC` from the last close: a dividend paid that day comes in with the close.
- **The ready-made screens add the stocks that come to match during the session**, among the 100 nearest at the close:
  in points of the RSI for the two with a threshold, in usual daily moves (next point) for the two that wait for a price
  to cross its 200-day average. Over 30 sessions up to December 2026, they held 95% of the stocks that fell below 30 the
  next day and 97% of those that rose above 70, against 89 and 97% by usual moves, and 98 to 99% of those that crossed
  their average. An open page asks for them every five minutes, twenty in each minute so that the other
  lists keep their requests, and for those it shows as often as for any list. Ten are asked for alone until they show
  that the session has started, and none once its last prices are in. `Screeners::NewMatches` reads them.
- **A member's scan does the same for any indicator that can read a day in progress** (ADR 0032), among the 100 assets
  nearest to its condition. An open page follows the first 20 new matches as closely as a list, one more request at
  most, and the others every five minutes: when the whole market rises, dozens can come to match. The distance is
  counted in the asset's own usual daily moves of the last few days, so it suits any indicator and any price. Over 59
  sessions and 16 conditions on US stocks, the 100 nearest held 86 to 100% of the next day's new matches for 12 of them,
  and 65 to 76% for the four that jump the most (Bollinger bands, CCI, ROC). A crossing leaves out what was past the
  line already. A list can mix markets, so each kind of asset in each currency shows for itself that its session has
  started.
- **An instrument page draws the current session.** Its request asks for prices every 5 minutes instead of
  one a day, and the same answer gives both the price and the line. The points are fetched again once they
  are 5 minutes old, and the line always ends at the current price. The session's line stays beside its
  daily close until the next session.
- **US stocks and ETFs show their last trade outside the session**, with its time and its change from the
  close, below the closing price. It comes in the request for the session's prices, which an open page then
  makes once a minute instead of every 10. Before the opening the source gives the current price without its
  trades, so the time shown is the one we asked at. The chart, the day's range and every other figure leave it out.
- **Lists show it too**, on the day of the trade, where a row can say the date of its close. A list's request holds the
  current price without its trades at any hour, so it costs none more. Pages about alerts and the simulator
  leave it out: their figures only follow the session.
- **A list says once what its prices share**, in their header: "Live", "Delayed", or the day that more than half of them
  closed on. A row only says what differs. The header changes with the rows, so an answer that leaves some out, their
  prices on the way, leaves it alone too. An open page sends what its header says in `shared`, and the rows drawn
  meanwhile say what it doesn't. A header above more rows than an answer covers keeps the day it gives, as the last
  ones rely on it.
- **The S&P 500, Nasdaq 100, Dow Jones and Russell 2000 show the change of their futures** while New York is
  closed. One request holds all four, once a minute at most, among those of the lists and never at the weekend, from
  Friday 5 p.m. to Sunday 6 p.m. in New York. The change starts from the
  futures' price as the index closed: the source's own starts from the last settlement, and still counts the session
  just after it. The source moves to the next contract around the Monday before each quarter's third Friday, a jump
  of about 1% that isn't a move, so `LiveQuotes::IndexFutures` leaves them out from the Thursday before to that day.
- **The guides' tables of latest figures follow the session** and nothing outside it, because the figures beside them are
  daily closes. They have their own address: guides write numbers in each language's way, lists don't.
- **A page left open doesn't keep its member signed in.** Its requests don't count as activity, and once the session
  has ended they get no redirect: Devise would send the member to their address after signing in again.
- **A reader can pause the prices**, as WCAG 2.2.2 asks of anything that updates by itself. The choice stays in the
  browser and goes with each request: the server answers once, says "Paused" where it would say "Live", and asks
  the page to stop. Pages without a button beside their prices have one in the footer.
- **A reader can keep the screen on** beside prices that can still move, before the opening and after the close
  included. Once trading ends the button goes and the screen sleeps again. The choice holds from page to page until
  the site is loaded again, never longer: a screen left on empties a battery. The home page goes without the button.
- **A page that gets no more answers says so.** Without a network, or after two failed requests in a row, "Live" and
  "Delayed" become "Not updating" until the next answer. One failure alone is usually a deploy: the page asks again
  after ten seconds. Only the newest request counts, so an older answer can't bring "Live" back.
- **An answer leaves the focus where it is.** It morphs what can hold it, a link or a button, and replaces only what
  can't. The page adds the streams itself, as `Turbo.renderStreamMessage` puts the focus back where it was a frame
  before, even on a field that the visitor has just left.
- **No switch.** The Flipper feature `live_quotes` could take it off every page until 2026-12-27. It was never needed:
  a refusal by the source pauses the requests by itself, and pages go back to the closes. Taking it off now needs a deploy.

## Consequences

- The words "live" and "real time" stay banned from every other text of the site
  (`spec/requests/data_freshness_claims_spec.rb`).
- A price can differ from the daily close stored later, which the source may still correct (ADR 0009).
- The source's terms bar commercial use (ADR 0010). Showing its current prices is more exposed to that than
  showing daily closes. A licensed source would replace `PriceSources::YahooQuotesService` alone.
- In development, jobs run inside the web server. There, a job started by a French page can change the
  language of a page being rendered at the same time: Action View wraps the `I18n` configuration, and the
  job's thread inherits that wrapper. Production runs jobs in processes of their own.
