# 0035 — AI assistants connect through an MCP server, by signing in or with a token

- Status: Accepted
- Date: 2026-12-26, amended 2026-12-27 (sign-in)

## Context

People ask their AI assistant about the markets, and it answers from memory. The Model Context Protocol (MCP) lets an
assistant ask us instead, and act for its user. The first version took access tokens only. Many assistants, such as
ChatGPT, accept nothing but a sign-in with OAuth.

## Decision

- **One address, `/mcp`, with the official `mcp` gem.** The protocol has five dated versions and changes often: the gem
  follows them. Each request stands alone (`stateless`) and gets a plain JSON answer, so any Puma worker can take it and
  no connection stays open.
- **A personal access token names the user.** They create one for each assistant, see it once, and can revoke it at any
  time. We keep its SHA-256 digest: the token is 40 random characters, so a slow hash would add nothing. A browser's
  session doesn't count, so another site can't use it, and any `Origin` is accepted.
- **An assistant can also sign in, with OAuth, on a server of our own made with Doorkeeper.** It opens a page of ours
  where the user signs in and approves. The metadata at `/.well-known/` tells it where. Access tokens still work, for
  scripts and for assistants that can't open a page.
  - **An assistant says who it is with a metadata document at its own address**, which the MCP specification prefers. We
    fetch it from its site, so that site vouches for the name. One without a document registers itself at
    `/oauth/register`: nothing vouches for it, and the page that asks for approval says so, in its title too. That page always names where
    the answer goes, and always asks, also when the assistant was connected before.
  - **One scope, `assistant`.** It opens `/mcp` and nothing else, so there is nothing to choose from.
  - **A sign-in must name `/mcp` as its target** (`resource`). A hostile MCP server could otherwise send its users to us
    to sign in, and get tokens that work here.
  - **Tokens last an hour**, and a refresh token stops once the tokens it gave are used. Disconnecting revokes both, and any code not used yet, so
    it takes effect at the next call.
  - Doorkeeper keeps only hashes of the tokens. Assistants are public clients: PKCE stands in for a secret.
- **A tool is a thin adapter** (`Assistant::Tool`, in `app/mcp/`) over what the site already does: the same search, prices,
  indicators, screener, simulation and leaderboard, and the services that the site's own forms call, which hold the
  limits. It starts from the user of the
  token, never from an id that the assistant sends.
- **Answers are computed results.** Daily closes go back one year at most, for one asset at a time, on Pro too. We don't
  hand out the prices in bulk: older periods are measured by `get_performance`, which gives the change between two dates,
  the largest fall and each calendar year. Every price and indicator has its date or time.
- **An agent is read as its page shows it.** `get_arena_agent` takes any public agent, Claude's with their reasons, and
  the user's private ones. The private agent of someone else is answered like one that doesn't exist.
- **An assistant can also trade**, by choosing what an agent made for it holds: [ADR 0036](0036-picks-from-an-ai-assistant.md).
- **Nothing can be deleted**, except an asset from the watchlist, which can be added back.
- **Limits are sentences.** An answer says which free limit was reached, when it starts again, that Pro has none, and
  where the pricing page is. An unknown symbol is an answer too, with the closest ones, and not an error.
- **The free plan has 50 calls a day, Pro has no limit.** Only tool calls count, in one `assistant_usages` row for each
  user and day, on both plans: that table says whether the feature is used. Every other limit is shared with the site: a
  scan takes one of the day's scans, and an alert, a saved screen, an agent or a backtest one of the plan's.
- **A backtest is started, then read.** `run_backtest` answers at once and `get_backtest` has the result, since a call
  that waited would hold a web server thread for minutes. Asking for the same one again gives the first one back.
- **A result comes with what it is worth.** The return next to the S&P 500 alone makes a list of today's survivors look
  like a talent for picking. `get_backtest` gives the sentences of the page on the equal split, the later starts and the
  random dates (ADR 0020, 0028), and its description asks the assistant to pass them on.
- **An assistant can ask whether a result was luck.** `check_backtest_settings` starts the page's check of a test's
  numbers ([ADR 0021](0021-arena-offer.md)), with the same limits as its button, and `get_backtest` then has it.
- **Backtests are compared by us, not by the assistant.** `list_backtests` gives returns over different dates, which it
  would put side by side. `compare_backtests` counts each over the days that they share.
- **Some answers come with a chart**, in the assistants that can show one: [ADR 0042](0042-charts-in-the-conversation.md).
- **A strategy is tested as asked, or refused.** The site's forms bring a number back into its strategy's range. A tool
  refuses it, and any setting that the strategy doesn't read, since the answer would be about another strategy.
- **An answer repeats the rules as they were understood**, in sentences and in the shape that the tools take, so an
  assistant can ask again with one number changed.
- **On Pro, "unlimited" means fair use, which bounds what the server does at once.** 30 calls a minute, one backtest at a
  time, 100 Arena agents and 100 saved screens for each account. Pro no longer has a limit of ten agents, ten saved
  screens or twenty backtests a day. The pricing page says so beside each "Unlimited" it applies to.

## Consequences

- `issuer` must be the exact address of the site, since assistants compare it letter for letter. A development server on
  another port than 3000 needs `OAUTH_ISSUER`.
- Fetching a metadata document holds a web server thread for up to ten seconds, so one is fetched at a time. A second
  sign-in at that moment fails, and works when tried again.
- Assistants that register themselves leave a row each time. `Maintenance::RetentionJob` deletes one 90 days after its
  last token, and `Rack::Attack` limits how many an address can add.
- An answer waits up to 2.5 seconds for a current price that a worker is fetching (ADR 0026), then gives the last close.
  That holds a Puma thread, so two answers wait at most, and the others go without. Assistants also leave the pages ten
  of the 30 price requests a minute.
- A connected assistant and a token outlive a change of password, as those of other services do, however long they stay
  idle. An email tells the user of each new one, and the page of the assistants lists them all, with the day of their
  last use.
- A new tool goes in `Assistant::Server::TOOLS`. Its description counts in the tokens of every conversation, so it stays
  short.
- An assistant may see only the names of the tools and the server's instructions before it chooses one. So a name says
  what the tool answers, and the first lines of `Assistant::Server::INSTRUCTIONS` name every kind of question the tools
  answer. Asked what $1,000 invested in the past had become, Claude Haiku found `run_simulation` 0 times out of 4,
  `simulate_investment` 7 times out of 12, and all 12 times once the instructions said that we work it out. The others
  guessed from memory, or searched the web.
- A model trusts its memory for the past of a well-known asset, whatever the tools are called. On twelve questions such as
  the S&P 500's worst year since 2000, Claude Haiku never used `get_performance`. It did 21 times out of 24 once the
  instructions told it to take prices and returns from the tools rather than from memory or the web.
- The answers go to the company behind the assistant. The privacy page says so.
