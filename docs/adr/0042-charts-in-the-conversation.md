# 0042 — A chart in the assistant's conversation

- Status: Accepted
- Date: 2026-12-28

## Context

Whoever asks an AI assistant about a backtest gets figures, and has to open our page to see its curve.
[MCP Apps](https://github.com/modelcontextprotocol/ext-apps/blob/main/specification/2026-01-26/apps.mdx), an extension of
the protocol of [ADR 0035](0035-ai-assistants.md), lets a tool name a page that the assistant shows beside the answer,
in a frame that can reach nothing but the assistant. Claude shows them on the web, on desktop and on phones.

## Decision

- **One page, `app/mcp/assistant/chart.html`, draws every chart.** A tool that includes `Assistant::Charted` hands it the
  presenter of the site's own page, so both draw the same lines: `get_backtest`, `compare_backtests`, `get_arena_agent`.
- **The points go in the answer's `_meta`**, which the protocol keeps for the page. The model reads what it read before.
  In `structuredContent`, some assistants would make it read them all, on its user's account.
- **400 days at most.** A conversation has no room for more, and an answer that is too long loses its chart.
- **No library.** The frame loads nothing from the network, so one would travel with each page: Chart.js is 220 KB, the
  page 13. The part of the protocol that it needs is a handful of messages, written out in it.
- **The conversation's colours.** Inks, fonts and borders are the assistant's own. Each of our line colours has another for
  the dark (`Arena::LineChart::DARK_COLORS`), checked in the same way for people who are colour-blind.
- **The answer holds data, never the page's own names**: days, amounts, the stake, colours, texts and the unit. The page
  draws it, and counts each percentage from the stake: the first amount already has the costs of the first purchases.
- **The answer says what the chart shows.** An agent's curve rolls its rounds into one another, so its answer gives that
  result too (`over_all_rounds`), next to the one of the round under way.
- **Without anything to draw, the page takes no room**: a test that is still running, a single day, or a refusal. A chart
  that fails is reported, and the answer goes without it.

## Consequences

- An assistant that shows no pages ignores all this: its answer is the same text.
- A conversation opened again may show an old answer in today's page, or keep the page it had. Only add to what
  `Assistant::Chart#to_h` sends. Anything else needs another `KEY` and another `URI`.
- `spec/system/assistant_chart_spec.rb` plays the assistant, with the frame and the security policy of the specification.
  How a real assistant frames the page can only be seen in it.
- `run_backtest` answers before its test ends, so it has no chart.
