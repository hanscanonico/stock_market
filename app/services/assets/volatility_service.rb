# frozen_string_literal: true

module Assets
  # How much each asset swung over the year that ends at a session, the steadiest first.
  class VolatilityService
    include Callable
    include CachedRead

    SESSIONS_PER_YEAR = 252
    # Fewer means that the asset started trading during the year, or that closes are missing.
    MIN_CHANGES = 240

    Row = Data.define(:symbol, :name, :volatility, :largest_fall)

    # Volatility is the standard deviation of the daily log returns, as a yearly rate.
    SQL = <<~SQL.squish
      WITH closes AS (
        SELECT asset_id, date, close::float8 AS close,
               LN(close::float8 / LAG(close::float8) OVER sessions) AS change,
               MAX(close::float8) OVER sessions AS peak
        FROM asset_values
        WHERE asset_id IN (:asset_ids) AND date BETWEEN :from AND :to AND close > 0
        WINDOW sessions AS (PARTITION BY asset_id ORDER BY date)
      )
      SELECT asset_id, STDDEV_SAMP(change) * SQRT(:sessions) * 100, MIN(close / peak - 1) * 100
      FROM closes
      GROUP BY asset_id
      HAVING COUNT(change) >= :min_changes AND MAX(date) = :to
    SQL

    def initialize(assets:, date:)
      @assets = assets.to_a.index_by(&:id)
      @date = date
    end

    def call
      return [] if @assets.empty?

      cache_read("volatility", UsSession.last_sync_finished_at&.to_i, @date, @assets.keys.sort,
                 skip_store_if: ->(rows) { rows.empty? || UsSession.syncing? }) { rows }
    end

    private

    def rows
      figures.map { |asset_id, volatility, largest_fall| row(@assets.fetch(asset_id), volatility, largest_fall) }
             .sort_by { |row| [row.volatility, row.symbol] }
    end

    def row(asset, volatility, largest_fall)
      Row.new(symbol: asset.symbol, name: asset.processed_name, volatility: volatility.round(1),
              largest_fall: largest_fall.round(1))
    end

    def figures
      Value.connection.select_rows(
        Value.sanitize_sql([SQL, { asset_ids: @assets.keys, from: @date.prev_year, to: @date,
                                   sessions: SESSIONS_PER_YEAR, min_changes: MIN_CHANGES }])
      )
    end
  end
end
