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
      return {} if @asset_ids.empty?

      ranked = Assets::Value
               .select("asset_id, date, close, volume, " \
                       "ROW_NUMBER() OVER (PARTITION BY asset_id ORDER BY date DESC) AS rn")
               .where(asset_id: @asset_ids)
               .on_or_before(@on)

      rows = Assets::Value.unscoped
                          .select("ranked.asset_id AS asset_id, ranked.date AS date, ranked.close AS close, " \
                                  "ranked.volume AS volume")
                          .from(ranked, :ranked)
                          .where("ranked.rn <= 3")
                          .order("ranked.asset_id, ranked.date DESC")

      rows.group_by(&:asset_id).transform_values do |values|
        current, prior, before_prior = values
        PricePoint.new(close: current.close, date: current.date, volume: current.volume, prev_close: prior&.close,
                       prev_date: prior&.date, prev_volume: prior&.volume, prev_prev_close: before_prior&.close)
      end
    end
  end
end
