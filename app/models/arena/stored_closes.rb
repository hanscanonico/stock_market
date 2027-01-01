# frozen_string_literal: true

module Arena
  # Some assets' stored bars between two days, read once.
  class StoredCloses
    def initialize(asset_ids:, from:, to:)
      @series = Assets::Value.where(asset_id: asset_ids, date: from..to).where("close > 0").order(:asset_id, :date)
                             .pluck(:asset_id, :date, :close, :low, :high).group_by(&:first)
                             .transform_values { |rows| [rows.map(&:second), rows.map { prices(it) }] }
    end

    # [date, close] of the newest close on or before +on+, nil without one.
    def last(asset_id, on)
      date, (close,) = bar(asset_id, on)
      [date, close] if date
    end

    # [low, high] of that bar, or its close twice where its range doesn't hold the close.
    def range(asset_id, on)
      _, (close, low, high) = bar(asset_id, on)
      return if close.nil?

      low.positive? && low <= close && close <= high ? [low, high] : [close, close]
    end

    private

    def prices(row) = row.drop(2).map(&:to_f)

    def bar(asset_id, on)
      dates, values = @series[asset_id]
      return if dates.nil?

      index = dates.bsearch_index { |date| date > on } || dates.size
      [dates[index - 1], values[index - 1]] if index.positive?
    end
  end
end
