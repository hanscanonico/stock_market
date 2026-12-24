# 0022 — Some funds and stocks trade in the Arena only by name

- Status: Accepted
- Date: 2026-12-23

## Context

A strategy without a chosen list ranks every asset the site follows. All Weather takes the ones that
move least, and a short Treasury fund, SHY, is already what it buys most. Cash funds such as SGOV move
less still: with them on the site, its book would be cash under six names. At the other end, a fund
built to return three times an index each day leads any ranking by recent gains, so the momentum agents
would hold the same bet with more risk.

People look these funds up, and want to test a rule on them.

## Decision

`arena: by_name` under a symbol in `config/symbols/<category>.yml` leaves it out of the pool that
strategies pick from: live agents, backtests over a category or the whole market, and Claude's daily
shortlist. An agent or a test that names the symbol can still trade it.

It is meant for cash funds, short-term bond funds and leveraged or inverse funds. SHY stays in the pool:
removing it would change running rounds.

It is also meant for stocks added because they are among the largest or most traded today. Many got there by
rising, so a test over past years that ranks every stock would pick them with that hindsight. Members of an
index such as the S&P 500 join the pool.

## Consequences

- Adding such a fund or stock to the site needs the flag, or the next daily run can buy it.
- Its page still offers to test a strategy on it.
- Flagging a symbol that agents hold makes them sell it at their next run.
