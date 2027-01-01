# frozen_string_literal: true

module Arena
  # Some assets' stored closes between two days, read once.
  class StoredCloses
    def initialize(asset_ids:, from:, to:)
      @series = Assets::Value.where(asset_id: asset_ids, date: from..to).where("close > 0").order(:asset_id, :date)
                             .pluck(:asset_id, :date, :close).group_by(&:first)
                             .transform_values { |rows| [rows.map(&:second), rows.map { |row| row.last.to_f }] }
    end

    # [date, close] of the newest close on or before +on+, nil without one.
    def last(asset_id, on)
      dates, closes = @series[asset_id]
      return if dates.nil?

      index = dates.bsearch_index { |date| date > on } || dates.size
      [dates[index - 1], closes[index - 1]] if index.positive?
    end
  end
end
