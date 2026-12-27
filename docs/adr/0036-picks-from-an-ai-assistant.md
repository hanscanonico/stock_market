# 0036 — A member's own AI assistant picks what an Arena agent holds

- Status: Accepted
- Date: 2026-12-27

## Context

Claude's models trade in the Arena, but only as the house's agents. A member could connect Claude or ChatGPT to their
account ([ADR 0035](0035-ai-assistants.md)) and have it test rules or create an agent that follows them, not have it
decide. "Let my AI trade against yours" is what the two halves of the feature suggest, and it costs us no API call.

The trap is time. The daily run comes at 10:45 UTC and trades at the closes of the day before. Picks sent that morning
and traded in that run would be bought at a price from before the news that the assistant has just read.

## Decision

- **A strategy without rules, `assistant_picks`.** Its agent holds the last list that its owner's assistant sent through
  `set_arena_picks`: the whole of what it should hold, best first. What is new on the list is bought, what is no longer
  there is sold, and an empty list means cash. Costs, prices, rounds and the leaderboard are those of every agent.
- **Picks trade at the closes of the day after they are sent, in UTC**, on every market. An Asian index closes hours
  before most assistants are asked, so the day itself would be too early for some assets. A list is an
  `Arena::Decision` ([ADR 0005](0005-claude-arena-decisions.md)) whose `as_of` is that next day. A second list on the
  same day replaces the first. One that may have traded can't be changed.
- **A round's first day is no exception for them.** Other agents trade that day at the last close, even one from before
  the round ([ADR 0023](0023-closed-markets.md)). A pick waits for a close dated its list's `as_of` or later.
- **A list stands until the next one**, through new rounds too. Claude's agents are asked each day and hold without an
  answer; an assistant is asked whenever its user wants.
- **A private agent starts with its first purchase**, so that its S&P 500 line starts at the same close. Public rounds
  start together: one whose picks have to wait begins in cash, and still counts as whole. An agent without a list has no
  round, which the health check doesn't count as a missed day.
- **Equal places.** Each pick gets one place's share of the free cash, and an empty place stays in cash, as with a
  member's own rules. So a list that grows finds money to buy with. There are no weights yet: the engine buys and sells
  whole holdings.
- **It can pick any asset that the Arena trades**, those kept for strategies that name them included.
- **It can start from what Claude's agents are shown.** `get_arena_brief` gives the same shortlist with the same figures
  (`Arena::ShortlistService`), so that a contest with Claude's agents compares choices and not facts. Its day is that
  of the last daily run: in the night, some markets have a newer close and others don't. It has no arguments, and its
  answer is kept until the next run, as reading the whole market takes seconds. Without it, assistants spent 7 to 16
  calls of the 50 that the free plan has a day, and settled for the names they already knew. With it, 4.
- **What the assistant wrote is for its user alone.** The reasons and the name it connected under show to the owner. A
  visitor sees the picks, and another member's assistant gets nothing but symbols, because text written by one
  assistant and read by another could pass for an instruction.
- **No backtest.** Nobody can say what an assistant would have picked in the past, and a model trained since then knows
  how it ended. `StrategyRegistry.replayable` leaves the strategy out.

## Consequences

- From a list to its trades there can be a day and a half, and more over a weekend. The tool says when.
- The free plan's one private agent can be such an agent. Ranking it in public takes Pro, like any other.
- `arena_decisions.model` holds a Claude model's id for the house, and the name of the connected assistant for a member.
- Whoever sends the picks, the user can dictate them. The page says "picks", not "the AI's performance".
