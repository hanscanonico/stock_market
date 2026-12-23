# frozen_string_literal: true

module Assets
  # How heavily an index traded on given days: the volume as a multiple of its average over the sessions before.
  class DayVolumesService
    include Callable
    include ArticleDataQueries

    SESSIONS_BEFORE = 20
    # Twenty sessions never span more days, holidays included.
    LOOKBACK_DAYS = 45

    def initialize(symbol:, dates:)
      @symbol = symbol
      @dates = dates
    end

    # { date => 1.8 }, without the days that lack a volume, or one in the sessions before.
    def call
      asset = find_assets([@symbol]).first
      cached("day_volumes", [asset], @dates) { compute(asset) } if asset
    end

    private

    def compute(asset)
      bars = asset.asset_values.where(date: (@dates.min - LOOKBACK_DAYS)..).order(:date).pluck(:date, :volume)
      positions = bars.each_with_index.to_h { |(date, _), position| [date, position] }
      @dates.index_with { |date| multiple(bars, positions[date]) }.compact
    end

    def multiple(bars, position)
      return if position.nil? || position < SESSIONS_BEFORE

      *before, volume = bars[(position - SESSIONS_BEFORE)..position].map { |_, traded| traded.to_f }
      volume * SESSIONS_BEFORE / before.sum if [*before, volume].all?(&:positive?)
    end
  end
end
