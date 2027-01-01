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
      asset_ids = @agent.choices(UniverseService.candidates(@agent)).pluck(:id)
      return if asset_ids.empty?

      traded = nth_date(asset_ids, book_offset: strategy.top_n - 1)
      [traded, *watched_starts.values].max unless traded.nil? || watched_starts.value?(nil)
    end

    # { symbol => its first day with the bars the rules need } for each instrument they read without trading it.
    def watched_starts
      @watched_starts ||= Asset.where(symbol: strategy.watched_symbols).to_h do |asset|
        [asset.symbol, nth_date([asset.id], book_offset: 0, bars: strategy.watched_bars_needed(asset.symbol))]
      end
    end

    private

    def strategy = @agent.strategy

    def nth_date(asset_ids, book_offset:, bars: strategy.bars_needed)
      Assets::Value.find_by_sql(
        [NTH_BAR_SQL, { asset_ids: asset_ids, months: strategy.months_needed, bar_offset: bars - 1,
                        book_offset: book_offset }]
      ).first&.date
    end
  end
end
