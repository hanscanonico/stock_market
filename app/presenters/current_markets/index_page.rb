# frozen_string_literal: true

module CurrentMarkets
  # Where the main markets stand: current prices while they are open, the last closes otherwise.
  class IndexPage
    # At most LiveQuotes::PriceList::MOST symbols, or the last ones would keep their daily close.
    GROUPS = {
      us_indexes: %w[^GSPC ^DJI ^IXIC ^RUT ^VIX],
      sectors: %w[XLB XLC XLE XLF XLI XLK XLP XLRE XLU XLV XLY],
      world: %w[^FTSE ^GDAXI ^FCHI ^STOXX50E ^N225 ^HSI ^GSPTSE],
      yields: %w[^IRX ^FVX ^TNX ^TYX],
      commodities: %w[GC=F SI=F HG=F CL=F NG=F],
      currencies: %w[EURUSD=X GBPUSD=X USDJPY=X],
      crypto: %w[BTC-USD ETH-USD]
    }.freeze

    Group = Data.define(:key, :prices)

    # A French reader looks at Paris first.
    EXCHANGES = { en: [NewYorkSession], fr: [ParisSession, NewYorkSession] }.freeze

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A single list, so that all its prices are asked for at once.
    def list = @list ||= LiveQuotes::PriceList.new(assets.values_at(*GROUPS.values.flatten).compact, drawn: true)

    def exchange_sessions = @exchange_sessions ||= EXCHANGES.fetch(@locale).filter_map(&:current_or_next)

    def groups
      by_symbol = list.prices.index_by { |live| live.asset.symbol }
      GROUPS.filter_map do |key, symbols|
        prices = by_symbol.values_at(*symbols).compact
        Group.new(key: key, prices: key == :sectors ? ranked(prices) : prices) if prices.any?
      end
    end

    # A group with a price on its way is left out, so that the page keeps the rows it shows until it comes.
    def known_groups
      known = list.known_prices
      groups.select { |group| (group.prices - known).empty? }
    end

    private

    def assets
      Asset.where(symbol: GROUPS.values.flatten).where.not(current_price_date: nil).index_by(&:symbol)
    end

    def ranked(prices)
      known, others = prices.partition(&:change)
      known.sort_by { [-it.change, it.asset.symbol] } + others
    end
  end
end
