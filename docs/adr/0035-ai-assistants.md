# 0035 — AI assistants connect through an MCP server, with a token of their user

- Status: Accepted
- Date: 2026-12-26

## Context

People ask their AI assistant about the markets, and it answers from memory. The Model Context Protocol (MCP) lets an
assistant ask us instead, and act for its user. The first version is to show whether people use it, before sign-in
with OAuth and more tools.

## Decision

- **One address, `/mcp`, with the official `mcp` gem.** The protocol has five dated versions and changes often: the gem
  follows them. Each request stands alone (`stateless`) and gets a plain JSON answer, so any Puma worker can take it and
  no connection stays open.
- **A personal access token names the user.** They create one for each assistant, see it once, and can revoke it at any
  time. We keep its SHA-256 digest: the token is 40 random characters, so a slow hash would add nothing. A browser's
  session doesn't count, so another site can't use it, and any `Origin` is accepted.
- **A tool is a thin adapter** (`Assistant::Tool`, in `app/mcp/`) over what the site already does: the same search, prices,
  indicators, screener, `PriceAlerts::CreateService` and the `Watchlists::` services. It starts from the user of the
  token, never from an id that the assistant sends.
- **Answers are computed results.** Daily closes go back one year at most, for one asset at a time, on Pro too. We don't
  hand out the prices in bulk. Every price and indicator has its date or time.
- **Nothing can be deleted**, except an asset from the watchlist, which can be added back.
- **Limits are sentences.** An answer says which free limit was reached, when it starts again, that Pro has none, and
  where the pricing page is. An unknown symbol is an answer too, with the closest ones, and not an error.
- **The free plan has 50 calls a day, Pro has no limit.** Only tool calls count, in one `assistant_usages` row for each
  user and day, on both plans: that table says whether the feature is used. A screener scan also takes one of the
  day's scans, shared with the site (`Screeners::Allowance`), and an alert one of the active alerts.
- **On Pro, "unlimited" means fair use, which bounds what the server does at once.** 30 calls a minute, one backtest at a
  time, 100 Arena agents and 100 saved screens for each account. Pro no longer has a limit of ten agents, ten saved
  screens or twenty backtests a day. The pricing page says so beside each "Unlimited" it applies to.

## Consequences

- An assistant that only signs in with OAuth can't connect yet. That comes with the second version.
- An answer waits up to 2.5 seconds for a current price that a worker is fetching (ADR 0026), then gives the last close.
  That holds a Puma thread, so two answers wait at most, and the others go without. Assistants also leave the pages ten
  of the 30 price requests a minute.
- A token outlives a change of password, as the tokens of other services do. The page of the assistants lists them all,
  with the day of their last use.
- A new tool goes in `Assistant::Server::TOOLS`. Its description is what the assistant chooses by, and counts in the
  tokens of every conversation, so it stays short.
- The answers go to the company behind the assistant. The privacy page says so.
