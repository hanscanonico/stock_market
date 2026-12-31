# 0050 — Dogs of the Dow: published lists by hand, the coming one ranked at the year's last close

- Status: Accepted
- Date: 2026-12-31

## Context

`/dogs-of-the-dow` answers whether the ten Dow stocks with the highest dividend yield at the last close of a year
beat the Dow over the next year, and follows the ten of the year under way. Three things stop a list from being
computed from what the app stores. The Dow's thirty members change: a past year can't be rebuilt from today's list.
A yield needs the dividend a company has declared, which the bars don't hold: a dividend raised for next quarter
(Amgen at the end of 2020 and of 2026), one paid twice a year (Disney) and one cut by a split (Honeywell, June 2026)
each make "last payment times four" wrong. And the list depends on the last close of the year, which the app stores
hours after it, on a holiday.

## Decision

- **`config/dogs_of_the_dow.yml` holds the data, with a source for each part.** The thirty members of the start of
  2016 and each change since, from S&P Dow Jones Indices' announcements; each year's published list with its yields
  (dogsofthedow.com); and the closes and dividends of companies no longer quoted (Walgreens Boots Alliance, in the
  lists of 2020 to 2024). `DogsOfTheDowLists` reads it.
- **A list that isn't published yet is ranked from a declared dividend.** Each of the thirty members has the regular
  dividend it declared for a year, with its source, written once a year in December. The ten highest yields at the
  last close of the year are the list. Until that close is stored, the page ranks at the newest one and says the list
  is provisional and as of which close. Once stored, the list is set, with no step after deploy. The close is read at
  the price of its day: dividends and splits gone ex later rescale the stored one (ADR 0009), and are undone.
- **Dividends count on both sides.** A stock's change is that of its stored closes, which take in dividends and the
  value of spin-offs; the Dow is the fund DIA, never `^DJI`, which leaves dividends out. A company that leaves the Dow
  during the year stays in that year's ten. Walgreens' change is its year-end close plus the dividends gone ex during
  the year, over the close before, without reinvestment within the year.
- **Luck is measured.** 1,000 groups of ten drawn from the year's thirty, with the year as the seed, give the share
  the ten did better than.

## Consequences

- Each December, the coming year needs its members' dividends; once dogsofthedow.com publishes the list, its yields
  can replace them, or `checked:` can record the day the two were compared. Without an entry, the page shows no
  coming list and the stock pages no link; `spec/models/dogs_of_the_dow_lists_spec.rb` fails from December 15, so the
  Sunday runs on coming dates warn ahead.
- Checked on 2026-12-31 against the published results without dividends (real closes, spin-offs left out, as the
  site counts them): 2016 to 2023 and 2025 all within 0.2 point.
- Bars the source rescaled wrongly move a year's figures until fixed in the stored bars (ADR 0009). The day of
  Honeywell's 1-for-2 reverse split and spin-off, 2026-06-29, falls 6.5% as stored and is unchecked: it touches only
  the draws of 2026.
