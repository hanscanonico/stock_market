# frozen_string_literal: true

module Arena
  # The USD close Arena::Quotes values each asset at, over bars read once, and carried over days without one, as a
  # position is (docs/adr/0015-arena-quotes.md).
  class MonkeyPrices
    BEFORE = 30 # days read before the first: Quotes judges a close by the two bars before it

    # +days+ in order.
    def initialize(assets, days:, fx_rates:)
      @fx_rates = fx_rates
      @bars = Assets::Value.uncached do
        Assets::Value.where(asset_id: assets.map(&:id), date: (days.first - BEFORE)..days.last).where("close > 0")
                     .order(:asset_id, :date).pluck(:asset_id, :date, :close, :volume)
      end.group_by(&:first)
      carried = {}
      @prices = days.index_with { |day| carried.merge!(usd_closes(assets, day)).dup }
    end

    # { asset id => USD price } of those priced on or before +day+, one of the days given.
    def on(day) = @prices.fetch(day)

    # The market interface Arena::Quotes reads.
    def execution_prices(asset_ids, on:)
      asset_ids.each_with_object({}) do |id, points|
        bars = @bars.fetch(id, [])
        at = (bars.bsearch_index { |bar| bar[1] > on } || bars.size) - 1
        points[id] = point(bars, at) unless at.negative?
      end
    end

    def usd_rates(currencies, on:) = @fx_rates.rates(currencies, on: on)

    private

    def usd_closes(assets, day)
      quotes = Quotes.new(market: self, on: day).for(assets)
      quotes.filter_map { |id, quote| [id, quote.usd_close.to_f] if quote.usd_close }.to_h
    end

    def point(bars, at)
      _, date, close, volume = bars[at]
      _, prev_date, prev_close, prev_volume = bars[at - 1] if at >= 1
      ExecutionPricesService::PricePoint.new(close:, date:, volume:, prev_close:, prev_date:, prev_volume:,
                                             prev_prev_close: (bars[at - 2][2] if at >= 2))
    end
  end
end
