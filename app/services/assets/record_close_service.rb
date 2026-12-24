# frozen_string_literal: true

module Assets
  # The highest close in an asset's history, and the first day it was reached. Nil without prices.
  class RecordCloseService
    include Callable
    include CachedRead

    Record = Data.define(:date, :close)

    def initialize(asset:)
      @asset = asset
    end

    def call
      cache_read("record_close", @asset.cache_fingerprint, official_closes) do
        date, close = [stored_record, *official_closes].compact.max_by { |day, price| [price, -day.jd] }
        Record.new(date: date, close: close.to_f) if date
      end
    end

    private

    def stored_record = @asset.asset_values.order(close: :desc, date: :asc).pick(:date, :close)

    # The source lacks the last session of some years.
    def official_closes = @official_closes ||= OfficialYearEnds.closes(@asset.symbol).to_a
  end
end
