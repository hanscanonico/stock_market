# frozen_string_literal: true

module Arena
  # What the Claude agents hold now, the reason they gave, and how each holding has done since they bought it.
  class StockPicksPage
    NOTES = 12
    LEADERS = 3
    RECENT_DAYS = 14

    Holding = Data.define(:asset, :agents, :change, :benchmark, :note) do
      def held_by = agents.size

      def models
        (StrategyRegistry.claude_keys & agents.map(&:strategy_key)).map do |key|
          StrategyRegistry.label_for(key).delete_prefix("Claude ")
        end
      end
    end
    Note = Data.define(:agent, :on, :rank, :reason)

    # Nil while no Claude agent holds anything.
    def self.build
      page = new
      page if page.held_on && page.holdings.any?
    end

    # The most widely held first, then the best since it was bought.
    def holdings
      @holdings ||= positions.group_by(&:asset)
                             .map { |asset, held| holding(asset, held.map { |position| position.round.agent }.uniq) }
                             .sort_by { |held| [-held.held_by, -(held.change || -Float::INFINITY), held.asset.symbol] }
    end

    # How the prices of the moment change the table.
    def live
      @live ||= LivePurchases.new(rounds: open_rounds, assets: positions.map(&:asset).uniq)
    end

    def valued_on = live.last_close_on

    def held_on
      @held_on ||= Snapshot.where(round: open_rounds).maximum(:date)
    end

    def agents_count = agents.size

    # Those tied for the most widely held; none when that says nothing. By symbol, as a search engine reads them.
    def leaders
      most = holdings.first.held_by
      tied = holdings.take_while { |holding| holding.held_by == most }.sort_by { |holding| holding.asset.symbol }
      most > 1 && tied.size <= LEADERS ? tied : []
    end

    def noted = holdings.select(&:note).first(NOTES)

    def traded_on
      @traded_on ||= trades.maximum(:executed_on)
    end

    # { asset => the agents that bought it } on the last day of trades. Holdings are compared, not trades: a round that
    # ends sells nothing, and the next one buys again what its agent keeps.
    def bought = @bought ||= by_asset(holders(positions) - holders(positions_before))
    def sold = @sold ||= by_asset(holders(positions_before) - holders(positions))

    def reason_that_day(asset, agents)
      given = note(asset, agents)
      given.reason if given&.on == traded_on
    end

    # Everything that Claude ever bought here, beside the purchases made at random.
    def record = @record ||= ClaudePage.build

    private

    def holding(asset, holders)
      done = live.changes(asset) || at_the_close[asset.id]
      Holding.new(asset: asset, agents: holders, change: done&.change, benchmark: done&.benchmark,
                  note: note(asset, holders))
    end

    # The newest reason of an agent that holds it, and the best ranked of that day.
    def note(asset, holders)
      holders.filter_map { |agent| note_by(agent, asset) }.min_by { |note| [-note.on.jd, note.rank] }
    end

    def note_by(agent, asset)
      decision = decisions[agent.id]
      index = decision&.pick_asset_ids&.index(asset.id)
      index && Note.new(agent: agent, on: decision.as_of, rank: index + 1, reason: decision.picks[index]["reason"])
    end

    # { agent id => its newest decision }, without those of a day whose trades are still to come.
    def decisions
      @decisions ||= Decision.status_succeeded.where(agent: agents, as_of: (held_on - RECENT_DAYS)..held_on)
                             .select("DISTINCT ON (arena_agent_id) id, arena_agent_id, as_of, picks")
                             .order(:arena_agent_id, as_of: :desc).index_by(&:arena_agent_id)
    end

    def at_the_close
      @at_the_close ||= PurchaseOutcomesService.call(round_ids: open_rounds.map(&:id), still_held: true)
                                               .index_by(&:asset_id)
    end

    def positions
      @positions ||= Position.status_open.where(round: open_rounds).includes(:asset, round: :agent).to_a
    end

    # What was held as the last day of trades began, in the round that each agent played until then: one that ended
    # since keeps its last positions open.
    def positions_before
      @positions_before ||= begin
        rounds = Round.where(agent: agents, started_on: ...traded_on).select("DISTINCT ON (arena_agent_id) id")
                      .order(:arena_agent_id, started_on: :desc)
        Position.where(arena_round_id: rounds, entry_date: ...traded_on, exit_date: [nil, traded_on..])
                .includes(:asset, round: :agent).to_a
      end
    end

    def holders(held) = held.map { |position| [position.asset, position.round.agent] }.uniq

    # The assets that the most agents traded first.
    def by_asset(pairs)
      pairs.group_by(&:first).transform_values { |traded| traded.map(&:last) }
           .sort_by { |asset, traders| [-traders.size, asset.symbol] }.to_h
    end

    def trades = Trade.joins(:round).where(arena_rounds: { arena_agent_id: agents.map(&:id) })

    def open_rounds = @open_rounds ||= Round.status_open.where(agent: agents)

    def agents
      @agents ||= Agent.listed.active.where(user_id: nil, strategy_key: StrategyRegistry.claude_keys).to_a
    end
  end
end
