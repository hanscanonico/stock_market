# frozen_string_literal: true

module Arena
  # The prior close feeds RebalanceService's day-over-day sanity check; single-row assets get
  # prev_close: nil.
  class ExecutionPricesService
    include Callable

    PricePoint = Struct.new(:close, :date, :prev_close, keyword_init: true)

    def initialize(asset_ids:, on:)
      @asset_ids = asset_ids.uniq
      @on = on
    end

    def call
      return {} if @asset_ids.empty?

      ranked = Assets::Value
               .select("asset_id, date, close, " \
                       "ROW_NUMBER() OVER (PARTITION BY asset_id ORDER BY date DESC) AS rn")
               .where(asset_id: @asset_ids)
               .on_or_before(@on)

      rows = Assets::Value.unscoped
                          .select("ranked.asset_id AS asset_id, ranked.date AS date, ranked.close AS close")
                          .from(ranked, :ranked)
                          .where("ranked.rn <= 2")
                          .order("ranked.asset_id, ranked.date DESC")

      rows.group_by(&:asset_id).transform_values do |values|
        current, prior = values
        PricePoint.new(close: current.close, date: current.date, prev_close: prior&.close)
      end
    end
  end
end
