# frozen_string_literal: true

module Arena
  # The first day on which top_n of the assets the agent picks from each have the prices its strategy needs, so the
  # opening round can fill its book. nil when they never get there.
  class EarliestBacktestStartService
    include Callable

    NTH_BAR_SQL = <<~SQL.squish
      SELECT nth.date FROM unnest(ARRAY[:asset_ids]::bigint[]) AS candidate(asset_id)
      CROSS JOIN LATERAL (
        SELECT date FROM asset_values WHERE asset_values.asset_id = candidate.asset_id
        AND (:months = 0 OR date >= (SELECT MIN(date) FROM asset_values WHERE asset_values.asset_id = candidate.asset_id)
                                    + make_interval(months => :months))
        ORDER BY date OFFSET :bar_offset LIMIT 1
      ) nth
      ORDER BY nth.date OFFSET :book_offset LIMIT 1
    SQL

    def initialize(agent:)
      @agent = agent
    end

    def call
      strategy = @agent.strategy
      asset_ids = @agent.choices(UniverseService.candidates(@agent)).pluck(:id)
      return if asset_ids.empty?

      Assets::Value.find_by_sql(
        [NTH_BAR_SQL, { asset_ids: asset_ids, months: strategy.months_needed, bar_offset: strategy.bars_needed - 1,
                        book_offset: strategy.top_n - 1 }]
      ).first&.date
    end
  end
end
