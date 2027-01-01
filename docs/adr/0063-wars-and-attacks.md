# 0063 — Wars and attacks: the events two published lists name, each from the last close before the news

- Status: Accepted
- Date: 2027-01-01

## Context

`/stocks-after-wars-and-attacks` answers what the S&P 500 did after wars and attacks, beside any day. The published
answers disagree because each firm keeps its own list: a year later the index had gained 3% on average for one, 14%
for another. Whoever picks the events can pick the answer, so the page needs a rule that nobody applies by looking
at prices, and its list in the open.

## Decision

- **An event counts when it is a war or an attack and at least two published lists name it with a date**, counted
  by publisher. `config/wars_and_attacks.yml` holds the lists read on 2027-01-01 and each event, with the lists that
  name it and a source; `WarList` reads it. A chart label without a date names nothing. Read: RBC Wealth Management
  (20 events, March 2026), LPL Research (two tables, 27 and 42, March 2026), Carson Investment Research (43,
  February 2026), YCharts (5, March 2026), First Trust (a table of 11 and a chart of wars with their years, October
  2026), Hartford Funds with Ned Davis Research (24, March 2026), Deutsche Bank Research as printed by DWS (28, July
  2024) and First Citizens Wealth (31, March 2026). Not read: LPL's January 2020 table (its image is gone), a full
  CFRA table, Deutsche Bank's own 32-event table of June 2025 and J.P. Morgan's 36 events (the page names none).
- **Left out by kind**: assassinations and attempts (Kennedy, Reagan, King), the oil embargo as such, coups,
  elections, impeachments, the Arab Spring, the Berlin Wall, missile tests (North Korea, 2017), the withdrawal from
  Afghanistan (2021), financial crises and tariffs. **Left out for one list only**: the U-2 (1960), the Bay of Pigs
  (1961) and the spy plane held in China (2001), RBC's; the Beirut barracks bombing (1983) and Georgia (2008),
  Hartford's; Venezuela (January 2026), Carson's; and the wars only First Trust's chart names (Chaco, Spanish Civil
  War, Falklands, Iran-Iraq, Bosnia and others).
- **One event per war or attack.** Where lists name different moments of one (RBC's lead-ups, LPL's "escalation"
  of February 17, 2022, the Tonkin resolution beside the incident, the 1973 war beside the embargo, Israel's and then
  the US strikes of June 2025), the event starts with the first attack. The invasion of Kuwait and Desert Storm stay
  two events, as RBC and Hartford list them.
- **The clock starts at the last New York close before the news**, in New York's time: a news after the close starts
  at that day's close (`after_close`), a news on a weekend or a holiday at the close before. For a secret event the
  news is the first public one (the Cuban crisis: the White House's noon announcement of the President's address on
  October 22, 1962; Afghanistan 1979: December 26). When the hour is unsure, the clock starts earlier, which never
  misses a reaction: Czechoslovakia 1939 from March 13 (German troops entered Ostrava on the 14th), Tet from January
  26, 1968 (the first attacks fell during New York's session of the 29th), Cambodia from April 28, 1970. The date the
  page gives is New York's, so Hamas's attack of October 7, 2023 reads October 6 (11:30 pm). New York traded on
  Saturday mornings until May 1952, but not in the summers from 1945: the closes lack those sessions, which moves the
  start of Pearl Harbor to Friday, December 5, 1941, as the page says. Korea (Saturday, June 24, 1950) fell on a
  closed summer Saturday.
- **The figures** (`WarsAndAttacks::CasesService`): the change after 1, 21, 63, 126 and 252 sessions, the lowest
  close within 252 sessions, and the sessions from the start to the first close back at its level after that low (0
  when it never closed lower). Some published tables count the first close back at the level even when a deeper
  fall follows; that count gives October 1973 one session, and the page says why it doesn't use it. Any day means
  every close from the first case's, over the same horizons and by the same counts. A period not over yet is blank
  and out of the counts.
- **Chance as in ADR 0045**, with `MarketEvents::Chance`: 1,000 random groups of as many ordinary days, for the
  median change, the share higher, the lowest close, the share closing 10% or more lower and the sessions to come
  back; no verdict under 20 cases. The page's words follow the test, never "no different" or "worse".
- **Cached until the index's next sync**, the list's digest in the key, and worked out by
  `MarketStatisticsPrewarmJob`. The file at `/stocks-after-wars-and-attacks.csv` holds every event with its lists,
  source and figures.

## Consequences

- LPL's second table and Carson's agree almost row for row (both cite CFRA and Strategas), and First Citizens' list
  follows Deutsche Bank's. Counted by publisher, eight events rest on LPL and Carson alone and three on Deutsche Bank
  and First Citizens alone. Counting each family once would leave those eleven out.
- The cases overlap (September and October 2001, 1956, 1979), and random ordinary days don't cluster that way, so the
  real chance of a gap is larger than the test shows: the page says so.
- A new event joins the file only once two lists name it, and its periods fill in as closes come.
