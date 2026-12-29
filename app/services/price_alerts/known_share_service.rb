# frozen_string_literal: true

module PriceAlerts
  # The id of a share that visitors know, to show on it what an alert on a price does.
  class KnownShareService
    include Callable
    include CachedUntilStockSync

    # Among this many of the most traded ones.
    KNOWN = 20

    def call
      cache_until_stock_sync("known_share") { shares.find { |share| Example.on(share) }&.id }
    end

    private

    # Those of the strategy tests first: everyone knows their names.
    def shares
      Assets::UsSession.new.stocks.most_traded_first.limit(KNOWN)
                       .partition { |share| Arena::Example::ASSETS.include?(share.symbol) }.flatten
    end
  end
end
