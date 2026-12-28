# 0021 — The first Arena agent is free, and Pro sells more agents and trade emails

- Status: Accepted
- Date: 2026-12-22

## Context

Only Pro users could run an Arena agent, so nobody could try the thing they were asked to pay for.
Backtests were open to every account with the same daily limit for all, and an account was needed
even to look at the form. Nothing brought a user back after their agent was created.

## Decision

- **Visitors can write a strategy; an account runs it.** The backtest form is public and indexed. A
  visitor who submits it is sent to sign up, and `Devise`'s stored location brings the same form back
  filled in.
- **The ready-made strategies show their results to everyone.** `Arena::ExampleBacktestsJob` runs each one
  over the last ten years, once a week, and `/alpha-arena/examples` compares them with simply holding.
  Most lose, and the page says so. Each strategy also runs on eight well-known assets, one at a time
  (`Arena::Example`, `example_symbol`), each with its own page. One asset replays in seconds, so these are
  renewed after every close and say whether the strategy holds the asset (`Arena::Stance`). An example is a
  backtest without an owner (`example_key`), renewed in place so its address never changes.
- **The free plan runs one live agent and ten backtests a day; Pro has no limit on either** (it ran ten
  agents and twenty backtests until 2026-12-26, ADR 0035). On both plans one backtest runs at a time, and
  an account holds at most 100 agents, since each trades every day. Users' own rules are open to both
  plans. The numbers live in `Entitlement` (ADR 0014).
- **The price is public.** `/pricing` is open to visitors, indexed and in the menu. Subscribing needs an
  account, so a visitor who presses the button signs up and comes back to the page.
- **Free agents are private.** Only Pro can put an agent on the public leaderboard, which is indexed
  and shows the name its owner typed: free sign-ups have been scripted before.
- **Pro users get an email when an agent trades.** `Arena::TradeEmailsJob` runs after the daily Arena
  job and sends one email per user, with the trades and each agent's standing against the S&P 500.
  No trades, no email. Each agent has its own switch.
- **Anyone with an account can follow a ready-made strategy's test on one asset.** `Arena::FollowEmailsJob`
  runs at 12:00 UTC, once the tests are renewed, and sends one email per user with the strategies that
  bought or sold, unless an email already said so before the close (ADR 0032). The free plan covers one,
  like alerts, so a visitor who tests nothing of their own has a reason to sign up; Pro has no limit, and a
  user back on the free plan gets the oldest one's emails only. A renewal replays ten years and can move old
  trades, so a follow stores the position its user last knew (`held`) and the last day it covered
  (`seen_through`): only a change of position made after that day is news.
- **Anyone with an account can get an email of what Claude bought and sold.** `Arena::ClaudeEmailsJob` runs at
  12:00 UTC and tells the last day of trades, with the reasons that the models gave. It is free, since the page
  it starts from, `/alpha-arena/stock-picks`, is public. `users.claude_emails_through` holds the last day told.
  Only the last day is ever told: one missed by an outage is not sent later.
- **Pro users can check the numbers of their own rules.** `Arena::SettingsCheckJob` runs a finished test
  again with each period, level and exit limit moved by 10 and 20% either way, one number at a time, as the
  public study of the ready-made strategies does. The two numbers of a rotation are too small for percentages:
  it holds one or two assets more or fewer, or compares one or two months more or fewer. A version that needs
  older prices than there were on the test's first day starts in cash until it has them. If that takes more than
  2% of the test's days, the check leaves it out: its result would tell more about the wait than about the
  number. The check works about a minute at a time, so other users' tests go in between, and refuses a test whose versions would take over
  30 minutes. A shared result shows the check to everyone.
- **The stamp moves for everyone.** `arena_agents.trades_emailed_at` advances for free users and for
  switched-off agents too, so upgrading or switching on never sends a backlog. Agents older than the
  feature were stamped by its migration. The plan is checked at
  send time, like the screener emails.
- **The leaderboard invites, it doesn't gate.** It links to the backtest form for everyone and shows no
  Pro prompt. Prompts appear at a free limit: the second agent, the eleventh backtest, the emails.

## Consequences

- A user who downgrades keeps their agents running, without emails, and can't add one.
- Users are handled one at a time. If one fails between moving their stamps and queuing their email,
  that email is lost rather than sent twice, and the others still go out.
- A visitor's strategy waits in the session cookie, which fits about four rules. A longer one is not
  kept, and the sign-up notice then doesn't promise it.
- The emails report what a user's own rules did with fake money. They never suggest a trade. Those
  about a followed strategy report its test in the same way.
