# frozen_string_literal: true

module Arena
  class LatestPricesService
    include Callable

    def initialize(asset_ids:, on:)
      @asset_ids = asset_ids.uniq
      @on = on
    end

    def call
      return {} if @asset_ids.empty?

      Assets::Value
        .select("DISTINCT ON (asset_id) asset_id, close")
        .where(asset_id: @asset_ids)
        .on_or_before(@on)
        .order(:asset_id, date: :desc)
        .each_with_object({}) { |row, h| h[row.asset_id] = row.close }
    end
  end
end
