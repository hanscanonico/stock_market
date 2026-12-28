# frozen_string_literal: true

module Assistant
  class GetArenaAgent < Tool
    include AgentFacts
    include Charted

    DECISIONS = 3

    tool_name "get_arena_agent"
    title "Read one Arena agent"
    description "One trading agent of the Alpha Arena, the user's own or a public one: its rules, what it holds, the " \
                "last 25 trades of its round under way, and its finished rounds next to the S&P 500. Claude's agents " \
                "give their reasons too, and an assistant_picks agent the last lists it was sent."
    takes({ id: { type: "string", minLength: 1, description: "As list_arena_agents and get_arena_standings give it" } },
          required: ["id"])
    annotations(**READS)

    def answer(id:)
      page = agent_page(clean(id))
      facts = facts_of_agent(page.agent)
      draw_curve(page, facts[:page]) if page.chart?
      facts.merge(standing(page)).merge(
        holdings: page.positions.map { |row| holding(row, page) },
        latest_trades: page.transactions.map { |trade| trade_facts(trade) },
        finished_rounds: finished_rounds(page), over_all_rounds: over_all_rounds(page),
        decisions: page.decisions.first(DECISIONS).map { |decision| decision_facts(decision, page) }.presence
      ).compact
    end

    private

    def draw_curve(page, address)
      notes = [(I18n.t("arena.agent.equity_note") unless page.agent.continuous?),
               (helpers.arena_outage_note(page.outage) if page.outage), I18n.t("assistant.chart.agent_note")]
      draw(page, title: page.title, about: I18n.t("arena.agent.equity"), note: notes.compact.join(" "), page: address)
    end

    def agent_page(slug)
      Arena::AgentPage.build(slug: slug, viewer: user, at_current_prices: true)
    rescue ActiveRecord::RecordNotFound
      raise NotFound, I18n.t("assistant.unknown_agent", id: slug)
    end

    def standing(page)
      round = page.round
      return { note: page.awaits_picks? ? I18n.t("assistant.awaits_picks") : page.not_started } unless round

      { since: round.started_on, as_of: valued_at(page), value_usd: rounded(page.current_value),
        cash_usd: rounded(round.cash_balance), costs_paid_usd: rounded(round.fees_paid),
        return_percent: rounded(page.current_return), sp500_return_percent: rounded(page.benchmark_return) }.compact
    end

    def holding(row, page)
      position = row[:position]
      AssetFacts.identity(row[:asset]).merge(
        shares: AssetFacts.figure(row[:shares]), bought_on: position.entry_date,
        bought_at: AssetFacts.figure(position.entry_price), price: AssetFacts.figure(row[:current_price]),
        price_as_of: row[:price_as_of]&.iso8601, price_note: row[:price_note], value_usd: rounded(row[:value]),
        gain_usd: rounded(row[:unrealized_pnl]),
        percent_of_the_money: (rounded(row[:value] * 100 / page.current_value) if page.current_value.positive?)
      ).compact
    end

    def trade_facts(trade)
      { on: trade.executed_on, side: trade.side, symbol: trade.asset.symbol, shares: AssetFacts.figure(trade.shares),
        price: AssetFacts.figure(trade.price), currency: trade.asset.currency_or_usd, fee_usd: rounded(trade.fee) }
    end

    def finished_rounds(page)
      return if page.track_record.empty?

      { counted: page.settled_count, beat_sp500_in: page.beaten_count,
        latest: page.track_record.map { |round| round_facts(round, page.cohort_sizes[round.ends_on]) } }
    end

    # What the chart shows, the round under way included.
    def over_all_rounds(page)
      return if page.track_record.empty? || !page.chart?

      { from: page.record.points.first.first, to: page.record.points.last.first, **figures_of(page.record),
        sp500_return_percent: (rounded(page.market.return_pct) if page.market),
        note: I18n.t("arena.agent.equity_note") }.compact
    end

    def round_facts(round, ranked)
      { from: round.started_on, to: round.ends_on, return_percent: rounded(round.return_pct),
        sp500_return_percent: rounded(round.benchmark_return_pct), rank: round.rank, ranked: ranked,
        note: (I18n.t("arena.record.partial") unless round.whole?) }.compact
    end

    def decision_facts(decision, page)
      return list_facts(decision) if page.agent.takes_picks?

      facts = { on: decision.as_of, model: helpers.arena_model_name(decision.model) }
      return { **facts, note: I18n.t("arena.agent.decisions.failed_note") } unless decision.status_succeeded?

      { **facts, reasoning: decision.rationale, picks: decision.picks.map { |pick| pick.slice("symbol", "reason") } }
    end

    def list_facts(list)
      { trades_from: list.as_of, sent_by: list.model, reasoning: list.rationale,
        picks: list.picks.map { |pick| pick.slice("symbol", "reason") } }.compact
    end
  end
end
