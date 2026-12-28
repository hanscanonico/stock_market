# 0041 — A rotation holds what rose the most, and chooses again from the day it started

- Status: Accepted
- Date: 2026-12-28

## Context

"Each month, hold the three sectors that rose the most" and "hold stocks while they rise, and bonds once they fall" are
among the strategies most written about. The Arena could test neither. A rulebook reads its rules every day and never
falls back on another asset, and a fixed mix chooses nothing.

## Decision

- **A third kind of recipe.** `Arena::Rotation` is a list of up to ten assets, how many of them to hold, over how many
  months to compare them, how often to choose again, and a refuge: what to hold in place of one that fell. The refuge is
  an asset or cash. Without one, it holds what fell all the same.
- **Periods are counted from the first day, not on the calendar.** The day of the month on which such a strategy chooses
  changes its result more than most of its settings do. Rotating between nine sectors from 1999 to 2026 turned $100,000
  into $285,839 or $599,319, depending on which of five days in the first month it began. A fixed mix goes back to its
  percentages on the calendar ([ADR 0040](0040-fixed-mixes.md)). Had a rotation done the same, the later starts shown
  beside a result would all have chosen on the same days, and hidden that luck.
- **The change is counted from the last close that is at least that many months old**, in the asset's own currency. An
  asset without a close that old isn't compared yet. With none to compare, it makes no choice, and tries again the next
  day.
- **Each place is an equal part of the whole**, taken again each time it chooses. One that no asset fills stays in cash.
  The refuge takes the place of each choice that fell, so it can hold several.
- **All of it on one day, or nothing**, as for a mix: that day is the first on which everything it sells or buys has a
  close of its own that can be trusted. To stay in cash is a choice too, and waits for a day on which something on the
  list trades. Made on a holiday, from the closes before it, that choice would keep it out for a whole period.
- **In rounds of a fixed length it chooses at the start of each**, whatever its schedule. Its sentences say so, and those
  of a mix too.
- **The refuge isn't one of its choices.** The equal split, the benchmark and the first day that a test can start on
  all read the list without it (`Arena::Ruled#listed_symbols`).
- **The record of trades is left out**, as for a mix, since holdings are sold in part.
- **Its number of assets and of months are told by the sentences** that describe it, and not repeated among its settings.
- **Four well-known rotations are tested for everyone to read**, over the same days as the classic portfolios
  (`Arena::ClassicRotation`). They are as close to their authors' versions as this recipe allows, and each page says what
  differs. Their comparison shows what each made from later first days, as that can matter more than which one it is.

## Consequences

- The engine agrees with a script written apart from it. Without costs, eight rotations over 12 to 33 years, on all four
  schedules, end within a dollar of it.
- A list may name an asset that didn't exist on the first day of a test. It joins once it has its months of prices, as
  with a rulebook, and the page says which and from when.
- An AI assistant sets a rotation up through `run_backtest` and `create_arena_agent`.
