# frozen_string_literal: true

module Arena
  # The first day on which top_n of the agent's universe each have the bars its strategy window reads, so the
  # opening round can fill its book. nil when the universe never gets there.
  class EarliestBacktestStartService
    include Callable

    NTH_BAR_SQL = <<~SQL.squish
      SELECT nth.date FROM unnest(ARRAY[:asset_ids]::bigint[]) AS candidate(asset_id)
      CROSS JOIN LATERAL (
        SELECT date FROM asset_values WHERE asset_values.asset_id = candidate.asset_id
        ORDER BY date OFFSET :bar_offset LIMIT 1
      ) nth
      ORDER BY nth.date OFFSET :book_offset LIMIT 1
    SQL

    def initialize(agent:)
      @agent = agent
    end

    def call
      strategy = @agent.strategy
      asset_ids = UniverseService.candidates(@agent).pluck(:id)
      return if asset_ids.empty?

      Assets::Value.find_by_sql(
        [NTH_BAR_SQL, { asset_ids: asset_ids, bar_offset: strategy.window_rows - 1, book_offset: strategy.top_n - 1 }]
      ).first&.date
    end
  end
end
