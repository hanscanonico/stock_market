# frozen_string_literal: true

module Articles
  # How often a leveraged currency position had lost half its margin, the level at which EU brokers close it.
  class MarginCloseOutsService
    include Callable
    include ArticleDataQueries

    # The source's closes of 2008 hold wrong rates for some pairs.
    FROM = Date.new(2010, 1, 1)
    HORIZONS = [5, 20, 60].freeze
    MARGIN_LOST = 0.5
    BUYER_AND_SELLER = [1, -1].freeze

    Row = Data.define(:symbol, :pair, :leverage, :as_of, :percents)

    # +leverages+ maps each pair's symbol to the EU limit for retail clients.
    def initialize(leverages:)
      @leverages = leverages
    end

    def call
      assets = find_assets(@leverages.keys)
      cached("margin_close_outs", assets, *@leverages.flatten) { assets.filter_map { |asset| row(asset) }.presence }
    end

    private

    def row(asset)
      bars = closes_since_last_hole(asset, from: FROM)
      return if bars.size <= HORIZONS.max || bars.first.first > FROM + START_TOLERANCE_DAYS

      leverage = @leverages.fetch(asset.symbol)
      Row.new(symbol: asset.symbol, pair: pair_name(asset.assetable), leverage: leverage, as_of: bars.last.first,
              percents: percents(bars.map(&:last), leverage))
    end

    def pair_name(exchange) = "#{exchange.base_currency}/#{exchange.quote_currency}"

    def percents(closes, leverage)
      lasted = closes.each_index.map { |opened| sessions_until_closed_out(closes, opened, MARGIN_LOST / leverage) }
      HORIZONS.index_with do |sessions|
        positions = lasted.first(closes.size - sessions).flatten(1)
        positions.count { |count| count && count <= sessions } * 100.0 / positions.size
      end
    end

    def sessions_until_closed_out(closes, opened, limit)
      later = closes[opened + 1, HORIZONS.max]
      BUYER_AND_SELLER.map do |side|
        index = later.index { |close| side * (1 - (close / closes[opened])) >= limit }
        index + 1 if index
      end
    end
  end
end
