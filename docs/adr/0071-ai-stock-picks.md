# 0071 — The stock lists AIs gave the press, each from the first close after its article

- Status: Accepted
- Date: 2027-01-01

## Context

"I asked ChatGPT for five stocks" is a kind of article of its own since 2023, and nobody goes back to check.
`/chatgpt-stock-picks` keeps score of every such list, beside the S&P 500 and the Nasdaq 100, for the question people
have before they reach Claude's own record in the Arena: has an AI ever been any good at this?

## Decision

- **One file, `config/ai_stock_picks.yml`, read by `AiStockPicks`**: each list with its publisher, author, the AI and
  its version when the article names one, the day the article came out, its link (and a second one when the list goes
  on in another article), a few words on what was asked in both languages, and its stocks or the amounts the AI gave.
  The two lists the stock picks race follows are read from `config/stock_picks_races.yml` (`race: true`).
- **The rule for a list, written before any figure was worked out** (January 1, 2027), and kept whatever it does to
  them. A list goes in when all of these hold:
  1. its article is public and dated, on the publisher's own site;
  2. the author or the publisher asked an AI model for stocks, and the article names the model: any model counts
     (ChatGPT, Grok, Claude, Bard, Gemini, DeepSeek...). A list someone else got and the article reports on is out, as
     is one a person picked and an AI only commented on;
  3. the AI gave stocks to buy or hold, not to sell or avoid, and not a price forecast for one stock. A list of
     individual stocks only: one holding any fund, bond, commodity or crypto is out, whatever the fund holds, as are
     sectors without named stocks. (Until the second review this kept stock funds and left out gold and Treasuries, so
     Finbold's list of June 2024 with SPY, EEM and VNQ was in; it leaves. It made +25% to January 1, 2027, against
     +52% for the lists counted, so its leaving raises their result by about half a point;)
  4. it names at least five stocks;
  5. it is the first version: an article going back to a list already published, to update or check it, is no new
     list. A new question for a new period is a new list, even with the same stocks. Each model of a contest between
     models is its own list.
  Every list found that passes goes in, good or bad, and none leaves. A list close to the line stays in: InvestorPlace's
  seven "next trillion-dollar companies" of March 2023 are stocks offered to buy, not a price forecast for one.
- **Where we looked**, on January 1, 2027, through the sites' WordPress APIs: the titles of every Finbold article since
  January 2023 (16,785) and of every Insider Monkey one (its search is closed, its archive by date isn't), and
  InvestorPlace's search for the models' names. Titles that name a model and stocks were read; 97 articles were read
  in full against the rule: 49 are in, the 48 left out are in the table at the end. Finder's search doesn't reach its
  investing pages and MoneyLion has none, so their lists come from web searches, as would a list from any other site.
  The page says where we looked and that the list of lists isn't complete.
- **Every stock named is looked for before a list can be left out** (changed at the second review, January 1, 2027).
  At first a stock counted only when it had a current US listing, and a list only with 80% of it priced. That left out
  the two lists of penny stocks Insider Monkey got in 2023 and 2024 and InvestorPlace's first list of electric vehicle
  stocks, and it dropped Bed Bath & Beyond from the meme stocks: the stocks missing were mostly ones that collapsed, so
  the rule flattered the lists. It was changed because of that lean, before any figure was worked out again, and it
  would have been whatever the new figures said. Now, for each stock named and not stored here, what became of it:
  - shares cancelled in bankruptcy with nothing for their holders count at nothing from that day, with the source
    (`wiped_out:` in the file: Bed Bath & Beyond, Fisker, Ideanomics, each from FINRA's or the company's notice);
  - a cash buyout counts at its price (`takeovers.yml`, ADR 0016);
  - a stock that moved over the counter, changed its name or merged keeps its real closes, under the ticker it trades
    as now (`named_as` says so): Volkswagen, BYD, Zomedica, Sunworks, Liquid Media, Cineverse for Cinedigm, Scienture
    for Trxade, COSCIENS for Aeterna Zentaris, and the listed ones, all added to `config/symbols/stock.yml` with
    `arena: by_name` (ADR 0022), so no strategy picks them unasked;
  - a stock never stored here counts at closes from a public price history (`closes:`, below).
  Then a list counts only with at least 80% of its parts priced, as before. All three lists left out come back in.
- **Three months old before it counts**: a list enters the averages, the recent ones and the ranking against random
  lists once three months have passed since its first close.
- **Each list was checked against its article**: the date against the page's publication time (the WordPress APIs of
  Finbold, Finder and InvestorPlace, the bylines of Insider Monkey and MoneyLion), the stocks and the amounts against
  the text. Finder UK's page came out on May 2, 2023, though Finder counts its fund from March 3: the list starts after
  the article (`own_start` says so on the page). Where the article wrote another ticker for the stock we count (Block's
  old SQ, Berkshire's A shares, Finder's typos AVG and ELI) the page says so (`named_as`), as it does for the share class
  chosen where the article names none or two (`assumed`, `of_two`). Finder's contest of November 2025 began about a
  week before its article, which gives no date for it: those two lists count from the article, and say so (`note`).
  Two Insider Monkey lists give their top five in a second article the same day (`continued_at`).
- **Bought at the close of the first session after the day the article came out**, whatever its hour, so never before
  it could be read; a weekend or a holiday moves it to the next session. In equal parts unless the AI gave amounts or
  shares; where the text gives only some (the rest in a picture), the others share what is left equally, and the list
  says so. Then left alone; stored closes take in dividends. A stock without a close on that session isn't priced, and
  the list is counted with the others, which the page names. A company bought for cash counts at the deal's price from
  its closing day (ADR 0016); one that stops trading, at its last close.
- **Beside SPY and QQQ over the same sessions, always both**: the S&P 500 alone would flatter the lists, which hold the
  large technology stocks the Nasdaq 100 holds.
- **Periods of 6 months, 1 year and 2 years**, in calendar months to the last session on or before the date, counted once
  that date has come, and until the newest session.
- **The answer's words follow the figures shown**: the first year of the lists at least a year old, and until now, each
  against both the S&P 500 and the Nasdaq 100 in the same sentence, with how many lists beat each; the stock on the
  most lists; and the lists bought three to twelve months ago, whether a smaller, equal or larger share of them is ahead
  of the S&P 500 than of the lists after a year. Two averages are called level when they stand two whole points apart
  or fewer as shown (`IndexPage.standing`), ahead or behind otherwise.
- **How little it proves, in figures**: the lists share stocks and months; the largest publisher's share of the lists
  counted; and, beside the count of lists that beat half of their random lists, how often the middle random list
  trailed the S&P 500, since random lists in equal parts are a lower bar when the largest companies lead. A table gives
  each publisher's lists until now, so one publisher's weight on the averages shows.
- **Chance beside it**: for each list, 1,000 random lists of as many stocks as it has priced, drawn from the members of
  the S&P 500 on the day its article came out (`Sp500.members_on`, ADR 0065) priced on its first session, in equal parts,
  to the newest session, with the list's key as seed (`StockPicksRaces::Draws`, which takes the size). Members gone
  since and not stored here are left out, as in the race.
- **Closes from public price histories (changed at the third review)**: three stocks a list names were never stored
  here and the source no longer gives their history. Their closes on the days the lists need are in `closes:`, with
  their sources, each from financialcontent.com's daily history and checked in a second page where one was found:
  | Stock | Day | Close | Checked in |
  |---|---|---|---|
  | Roku | 2023-12-26 | 94.90 | not found (a search excerpt of kurzy.cz gives the same closes on Dec 28 and 29) |
  | Roku | 2024-06-26 | 57.16 | not found |
  | Roku | 2024-12-26 | 79.48 | MarketBeat, as the close before Dec 27 (search excerpt) |
  | Roku | 2025-12-26 | 112.08 | financecharts.com (search excerpt) |
  | Sealed Air | 2024-07-03, 2025-01-03, 2025-07-03 | 34.62, 33.72, 32.46 | kurzy.cz |
  | Walgreens | 2024-12-26 | 9.68 | kurzy.cz |
  | Walgreens | 2025-06-26 | 11.38 | kurzy.cz, stockanalysis.com |
  They are raw closes, so the dividends paid in between are left out: about 4% of Sealed Air's price and 2.6% of
  Walgreens's, under half a point on each of their lists. Sealed Air and Walgreens count at their cash price after
  their deals. Roku was bought by Fox on November 6, 2026 for $95.30 cash and 0.9799 Fox Class A share, which closed
  at $66.64 that day ([Fox's release](https://www.sec.gov/Archives/edgar/data/0001754301/000119312526451888/d141597dex991.htm)):
  it counts at their sum, $160.60, from that day on, as a cash buyout counts at its price, and Fox's moves since are
  not counted. Before this, Walgreens was left out: at +18% it was below the rest of its list (+32.7%), so leaving
  it out had raised the list.
- **Splits the source missed**: COSCIENS's 1-for-150 consolidation and 50-for-1 split of July 3, 2026 (net one new
  share per three) isn't in the source's history, which showed it at −31% where its holders lost 77%. It is put
  right in `rescaled_bars.yml` (ADR 0009) at its first import, as it isn't stored yet, with
  [its notice](https://www.streetinsider.com/Globe+Newswire/COSCIENS+Biopharma+Inc.+Completes+Share+Capital+Amendment/26730739.html).
  Every small or renamed stock added was searched for one-day moves near a whole ratio (×2, ×3, ×1/10...) without a
  recorded split: the others found trade at a fraction of a cent (Sunworks, Liquid Media), where a tick is such a
  move, or came on many times the usual volume, as real news does.

## Consequences

- A new list is one entry in the file, with `checked_on` moved to the day we last looked; the page follows by itself.
- The page names no site it couldn't read: it says the list of lists isn't complete, with the day we last looked.
- Until the stocks added have their history, their lists are counted without them; with it, the figures were worked
  out on January 1, 2027 from production closes and the source's history of the new ones, by the page and by a separate
  script, and matched.
- Most lists come from one publisher (Finbold, 24 of the 51 counted on January 1, 2027), and many hold the same large
  companies: the page says how little that proves rather than hiding it.

## Articles read in full and left out


- The share pictures (`public/share/ai_stock_picks-*.png`) are fixed files, dated on the picture.
| Published | Article | Out because |
|---|---|---|
| 2023-08-20 | [Insider Monkey 1184345](https://www.insidermonkey.com/blog/10-stocks-chatgpt-said-will-make-me-rich-in-10-years-1184345/) | revisit of 1130781 (same March 2023 answer, with returns) |
| 2023-08-25 | [Finbold 125335](https://finbold.com/chatgpt-portfolio-picks-nvidia-stock-as-its-largest-holding/) | Rule 2: third-party GPT Portfolio reported on |
| 2023-09-19 | [Finbold 129059](https://finbold.com/gpt-2-0-portfolio-goes-live-here-are-its-stock-holdings/) | Rule 2: third-party GPT 2.0 Portfolio reported on |
| 2023-09-21 | [Finbold 129332](https://finbold.com/heres-how-a-chatgpt-2-0-portfolio-picks-its-winning-stocks/) | Rule 2: third-party GPT 2.0 Portfolio reported on (also a revisit, rule 5) |
| 2023-10-19 | [Insider Monkey 1207582](https://www.insidermonkey.com/blog/chatgpt-stock-advice-5-recent-stock-recommendations-1207582/) | Top-5 companion of the longer list published the same day (1207580) |
| 2023-12-07 | [Insider Monkey 1234077](https://www.insidermonkey.com/blog/5-stocks-chatgpt-says-will-make-me-rich-in-10-years-2-1234077/) | Top-5 companion of the longer list published the same day (1234081) |
| 2023-12-29 | [Finbold 146152](https://finbold.com/chatgpt-picks-5-commodities-to-buy-for-the-start-of-2024/) | Rule 3: commodities (and bitcoin), no stocks |
| 2023-12-30 | [Finbold 146386](https://finbold.com/google-bard-picks-4-commodities-to-buy-for-start-of-2024/) | Rule 3: commodities and bitcoin, no stocks |
| 2024-01-06 | [Finbold 147725](https://finbold.com/ai-picks-3-promising-sharding-blockchains-to-invest-in-2024/) | Rule 3: cryptocurrencies |
| 2024-02-15 | [Finbold 155302](https://finbold.com/chatgpt-builds-a-portfolio-for-conservative-investors/) | Rule 3: asset-class allocation (mostly bonds), no named stocks |
| 2024-04-02 | [Finbold 165605](https://finbold.com/ai-stocks-to-watch-right-now/) | Rule 2: Finbold's own stock list; no AI model was asked |
| 2024-06-15 | [Finbold 183781](https://finbold.com/chatgpt-4o-builds-an-ideal-stock-portfolio-for-the-second-half-of-the-year/) | Rule 3 since the second review: holds three funds (SPY, EEM, VNQ) |
| 2024-06-16 | [Finbold 183892](https://finbold.com/heres-chatgpt-4os-recession-proof-stock-and-crypto-portfolio/) | Rule 3: portfolio mixes stocks with crypto and a gold ETF |
| 2024-07-30 | [Finbold 192601](https://finbold.com/chatgpt-4o-builds-ideal-ai-stock-portfolio-after-q2-earnings-seasons/) | Rule 4: four stocks |
| 2024-08-08 | [Finbold 194174](https://finbold.com/chatgpt-4o-builds-ideal-winning-stock-and-crypto-portfolio-from-current-market-crash/) | Rule 3: portfolio mixes stocks with crypto (stock part is also only four) |
| 2024-08-19 | [Finbold 196208](https://finbold.com/chatgpt-4o-picks-top-political-stock-traders-to-follow-in-2024/) | Rule 3: picks politicians to follow, not stocks |
| 2024-08-19 | [Finbold 196222](https://finbold.com/chatgpt-4o-picks-the-top-congress-bought-stocks-for-end-of-2024/) | Rule 4: three stocks |
| 2024-10-29 | [Finbold 209672](https://finbold.com/this-ai-etf-holds-19-of-its-portfolio-in-nvidia-google-and-microsoft/) | Rule 2: article about a third-party AI ETF (CHAT); no AI model asked |
| 2025-01-01 | [Finbold 224868](https://finbold.com/ai-builds-u-s-politicians-stock-portfolio-for-2025/) | Rule 4: three stocks |
| 2025-01-21 | [Finbold 230537](https://finbold.com/ai-predicts-michael-burry-portfolio-for-q1-2025/) | Rule 2: Michael Burry's holdings, with price forecasts from Finbold's AI tool (also rule 3) |
| 2025-02-05 | [Finbold 234991](https://finbold.com/deepseek-ai-builds-the-ideal-stock-portfolio-for-2025/) | Rule 3: portfolio mixes stocks with treasuries (10%) |
| 2025-02-08 | [Finbold 235778](https://finbold.com/deepseek-ai-builds-stock-portfolio-for-q1-2025-earning-season/) | Rule 4: three stocks |
| 2025-03-30 | [Finbold 242290](https://finbold.com/chatgpt-builds-ideal-stock-portfolio-for-q2-2025/) | Rule 4: four stocks |
| 2025-06-13 | [Finbold 247012](https://finbold.com/chatgpt-builds-a-1000-ww3-stock-portfolio/) | Rule 3: stock portfolio mixed with a gold ETF (GLD, commodity) |
| 2025-07-01 | [Finbold 248165](https://finbold.com/ai-builds-ideal-dividend-stock-portfolio-for-h2-2025/) | Rule 4: three stocks |
| 2025-08-09 | [Finbold 250715](https://finbold.com/chatgpt-picks-two-2025-ipos-to-buy-now/) | Rule 4: two stocks |
| 2025-09-13 | [Finbold 253121](https://finbold.com/chatgpt-5-builds-millionaire-maker-stock-portfolio-for-q4-2025/) | Rule 4: only two stocks named |
| 2025-10-20 | [InvestorPlace 3311020](https://investorplace.com/smartmoney/2025/10/how-this-5-stock-ai-portfolio-outperformed-every-index/) | promotion of TradeSmith's own Super AI trading product; no AI was asked and no stock list given |
| 2025-12-22 | [Finbold 259489](https://finbold.com/chatgpt-investment-predictions-for-2026/) | Rule 3: market outlook by asset class, no stock picks |
| 2026-01-13 | [Finbold 260517](https://finbold.com/chatgpt-builds-an-ideal-2026-ev-stocks-portfolio/) | Rule 4: three stocks |
| 2026-02-15 | [Finbold 262277](https://finbold.com/chatgpt-picks-2-dividends-to-buy-in-2026/) | Rule 4: two stocks |
| 2026-04-03 | [Finbold 264988](https://finbold.com/claude-ai-autonomous-portfolio-just-launched-it-picked-these-stocks-to-beat-the-market/) | Rule 2: third-party Claude autonomous portfolio reported on |
| 2026-04-28 | [Finbold 266651](https://finbold.com/ai-builds-2026-u-s-midterms-stock-portfolio/) | Rule 4: three stocks |
| 2026-05-11 | [Insider Monkey 1756298](https://www.insidermonkey.com/blog/groks-latest-stock-portfolio-in-2026-elon-musks-ai-chatbots-top-5-stock-picks-1756298/) | third-party account's Grok picks; also top-5 companion of 1756297 |
| 2026-05-11 | [Insider Monkey 1756297](https://www.insidermonkey.com/blog/groks-latest-stock-portfolio-in-2026-elon-musks-ai-chatbots-top-10-stock-picks-1756297/) | stocks highlighted by a third-party X account, not asked by the publisher |
| 2026-05-28 | [Insider Monkey 1765472](https://www.insidermonkey.com/blog/claude-stock-portfolio-top-5-stocks-to-buy-according-to-ai-chatbot-1765472/) | third-party account's portfolio; also top-5 companion of 1765471 |
| 2026-05-28 | [Insider Monkey 1765471](https://www.insidermonkey.com/blog/claude-stock-portfolio-top-10-stocks-to-buy-according-to-ai-chatbot-1765471/) | third-party account's Claude portfolio (Autopilot) |
| 2026-06-15 | [Finbold 269968](https://finbold.com/we-asked-chatgpt-to-build-an-elon-musk-inspired-investment-portfolio/) | Rule 3: mixes stocks with bitcoin and cash (also only two named stocks) |
| 2026-06-29 | [Finbold 270853](https://finbold.com/chatgpt-picks-the-ideal-time-to-buy-spacex-stock/) | Rule 4: one stock (entry timing and price levels) |
| 2026-07-12 | [Finbold 271538](https://finbold.com/chatgpt-picks-the-best-magnificent-7-dividend-stock-to-buy-in-2026/) | Rule 4: one pick (best Mag 7 dividend stock), with a ranking of the five dividend payers |
| 2026-08-07 | [Insider Monkey 1807984](https://www.insidermonkey.com/blog/claude-ais-newest-stock-picks-are-also-hedge-fund-favorites-one-breakout-biotech-one-ai-chip-bet-1807984/) | third-party account's trades; only two stocks |
| 2026-08-20 | [Insider Monkey 1821373](https://www.insidermonkey.com/blog/gemini-ai-stock-portfolios-new-addition-nextera-energy-nee-1821373/) | Rallies AI-run portfolio; single stock |
| 2026-10-12 | [Insider Monkey 1852859](https://www.insidermonkey.com/news/claude-ai-portfolio-8-best-performing-stocks-in-2026-1852859/) | Rallies AI-run portfolio, ranked by gain since entry |
| 2026-10-23 | [Insider Monkey 1858490](https://www.insidermonkey.com/news/gemini-latest-stock-portfolio-7-stock-picks-1858490/) | Rallies AI-run portfolio |
| 2026-10-23 | [Insider Monkey 1858701](https://www.insidermonkey.com/news/gemini-latest-stock-portfolio-top-4-stock-picks-1858701/) | Rallies AI-run portfolio; also Top-4 companion of 1858490 |
| 2026-10-28 | [Insider Monkey 1858177](https://www.insidermonkey.com/news/chatgpt-latest-stock-portfolio-10-stock-picks-1858177/) | Rallies AI-run portfolio |
| 2026-10-28 | [Insider Monkey 1858939](https://www.insidermonkey.com/news/chatgpt-latest-stock-portfolio-5-stock-picks-1858939/) | Rallies AI-run portfolio; also Top-5 companion of 1858177 |
| 2026-12-03 | [Insider Monkey 1873027](https://www.insidermonkey.com/news/claude-stock-portfolio-10-stock-picks-and-performance-six-months-later-1873027/) | revisit of 1765471 (performance update) of a third-party portfolio |
