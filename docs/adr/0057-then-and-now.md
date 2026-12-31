# 0057 — Two stretches laid over each other are counted against every month, by spells

- Status: Accepted
- Date: 2026-12-31

## Context

People lay the AI boom over the dot-com bubble, or the market over 1929, and conclude from how alike the two lines
look. Two lines chosen afterwards often look alike, and saying so without a count misleads. The page has to show how
often any other month looked as alike, what came next, and that likeness says nothing of size.

## Decision

- **`/then-and-now` lays two stretches of one asset, or of two, over each other**, both from 0%, on one scale in
  percent, with an axis that counts sessions. The older line goes on, dashed and paler, for as long again as the
  newer one has run (at least 750 sessions), and never past the last close: there is no line into the future.
- **What the older line did next is told in order**: each rise to a new high, and the low of each deep fall before
  it made up the loss. Past three legs, only the deepest fall and the last one not made up, said to be among others;
  the text always ends where the line stops. A fall is deep from 20% below the highest close since the session reached,
  as on the bear markets page; counting from older highs would call a line already far down "falling" at once.
  "Kept rising" is said only when no deep fall came first and the line was at its highest so far ("went higher"
  otherwise); a fall from below an earlier top names its high as the highest close since the session reached. The
  table shows the same sessions.
- **Four ready pairs** (`ThenAndNow::ReadyPair::ALL`) have their own address, words and share picture; only they and
  the index go in the sitemap. They are cached until the next sync and worked out by `MarketStatisticsPrewarmJob`.
- **Anyone may draw their own pair without an account**, from a GET form whose address opens without JavaScript.
  It is noindex and uncached; its inputs are cut to a few characters, a day without a close takes the next session,
  and the worst case on production data (the S&P 500 over ten years) takes well under a second.
- **Likeness is the correlation of the two lines' closes**, and only from 250 to 2,520 sessions side by side. Two
  stretches of one asset that share sessions get none, as they would look alike for that reason alone.
- **Every month-end is compared with the older line** the same way, on the newer asset, from the first month that
  has as many sessions behind it (and after June 1952 on US indexes, when Saturday sessions ended). A month counts
  as alike from the pair's own likeness, rounded to two decimals. Months next to each other share most of their
  sessions, so they are grouped in spells, which end after a year without an alike month; the page lists the spells
  and gives no share of what came next under 10 spells with a year after them.
- **What came next** is the change a year later, set beside the same change after any month. The page says how
  many alike months were near a straight line, which is how most rises look, and it says once that nothing here is
  a forecast.

## Consequences

- A visitor's pair costs one read of the asset's closes and a scan of its months, uncached: one address may ask 30
  a minute (`own_pairs/ip` in `config/initializers/rack_attack.rb`).
- The starting days of the ready pairs were chosen afterwards, and the page says so.
- The likeness of an asset with closes since 1928 is counted from 1954 on, so the 1929 pair compares 70 years of
  months, not all of them.
