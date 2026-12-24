# frozen_string_literal: true

module Arena
  # What the Claude agents hold now, the reason they gave, and how each holding has done since they bought it.
  class StockPicksPage
    NOTES = 12
    LEADERS = 3
    RECENT_DAYS = 14

    # +row+ is a PurchaseOutcomesService::Row over the open positions only.
    Holding = Data.define(:asset, :agents, :row, :note) do
      def held_by = agents.size
      def change = row&.change
      def benchmark = row&.benchmark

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
      page if page.holdings.any?
    end

    # The most widely held first, then the best since it was bought.
    def holdings
      @holdings ||= positions.group_by(&:asset)
                             .map { |asset, held| holding(asset, held.map { |position| position.round.agent }.uniq) }
                             .sort_by { |held| [-held.held_by, -(held.change || -Float::INFINITY), held.asset.symbol] }
    end

    def held_on
      @held_on ||= Snapshot.where(round: open_rounds).maximum(:date)
    end

    def agents_count = agents.size

    # Those tied for the most widely held; none when that says nothing.
    def leaders
      most = holdings.first.held_by
      tied = holdings.take_while { |holding| holding.held_by == most }
      most > 1 && tied.size <= LEADERS ? tied : []
    end

    def noted = holdings.select(&:note).first(NOTES)

    def traded_on
      @traded_on ||= trades.maximum(:executed_on)
    end

    # { "buy" => { asset => how many agents bought it } }, for the last day that they traded.
    def last_trades
      @last_trades ||= begin
        counts = trades.where(executed_on: traded_on).group(:side, :asset_id)
                       .distinct.count("arena_rounds.arena_agent_id")
        assets = Asset.where(id: counts.keys.map(&:last)).index_by(&:id)
        counts.sort_by { |(_, id), count| [-count, assets.fetch(id).symbol] }
              .group_by { |(side, _), _| side }
              .transform_values { |rows| rows.to_h { |(_, id), count| [assets.fetch(id), count] } }
      end
    end

    # Everything that Claude ever bought here, beside the purchases made at random.
    def record = @record ||= ClaudePage.build

    private

    def holding(asset, holders)
      Holding.new(asset: asset, agents: holders, row: rows[asset.id], note: note(asset, holders))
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

    # { agent id => its newest decision }
    def decisions
      @decisions ||= Decision.status_succeeded.where(agent: agents, as_of: RECENT_DAYS.days.ago.to_date..)
                             .select("DISTINCT ON (arena_agent_id) id, arena_agent_id, as_of, picks")
                             .order(:arena_agent_id, as_of: :desc).index_by(&:arena_agent_id)
    end

    def rows
      @rows ||= PurchaseOutcomesService.call(round_ids: open_rounds.ids, still_held: true).index_by(&:asset_id)
    end

    def positions = Position.status_open.where(round: open_rounds).includes(:asset, round: :agent)

    def trades = Trade.joins(:round).where(arena_rounds: { arena_agent_id: agents.map(&:id) })

    def open_rounds = Round.status_open.where(agent: agents)

    def agents
      @agents ||= Agent.listed.active.where(user_id: nil, strategy_key: StrategyRegistry.claude_keys).to_a
    end
  end
end
