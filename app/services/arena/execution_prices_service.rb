# frozen_string_literal: true

module Arena
  # The two prior closes feed Arena::Quotes' day-over-day sanity check; missing rows come back nil.
  class ExecutionPricesService
    include Callable

    PricePoint = Struct.new(:close, :date, :volume, :prev_close, :prev_date, :prev_volume, :prev_prev_close,
                            keyword_init: true)

    def initialize(asset_ids:, on:)
      @asset_ids = asset_ids.uniq
      @on = on
    end

    def call
      Assets::Value.trailing_by_asset(@asset_ids, 3, as_of: @on).transform_values do |values|
        current, prior, before_prior = values.reverse
        PricePoint.new(close: current.close, date: current.date, volume: current.volume, prev_close: prior&.close,
                       prev_date: prior&.date, prev_volume: prior&.volume, prev_prev_close: before_prior&.close)
      end
    end
  end
end
