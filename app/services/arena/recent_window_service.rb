# frozen_string_literal: true

module Arena
  # Each asset's trailing rows, oldest first, none dated after as_of: the no-lookahead boundary of ADR 0005.
  class RecentWindowService
    include Callable

    # Sized for the heaviest indicator's warmup; mirrors EvaluateIndicatorAlertsJob's trailing loading.
    DEFAULT_ROWS = 250

    # Selects only what strategies and the decision brief read; any other column raises MissingAttributeError.
    WINDOWS_SQL = <<~SQL.squish
      SELECT recent.*
      FROM unnest(ARRAY[:asset_ids]::bigint[]) AS wanted(asset_id)
      CROSS JOIN LATERAL (
        SELECT id, asset_id, date, close, volume
        FROM asset_values
        WHERE asset_values.asset_id = wanted.asset_id AND asset_values.date <= :as_of
        ORDER BY asset_values.date DESC
        LIMIT :rows
      ) recent
      ORDER BY recent.date
    SQL

    def initialize(assets:, as_of:, rows: DEFAULT_ROWS)
      @assets = assets
      @as_of = as_of
      @rows = rows
    end

    def call
      windows = values.group_by(&:asset_id)
      @assets.index_with { |asset| windows.fetch(asset.id, []) }
    end

    private

    def values
      return [] if @rows.zero? || @assets.empty?

      Assets::Value.find_by_sql([WINDOWS_SQL, { asset_ids: @assets.map(&:id), as_of: @as_of, rows: @rows }])
    end
  end
end
