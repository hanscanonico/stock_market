# frozen_string_literal: true

module LiveQuotes
  # { asset id => InstrumentPrice }, for assets that nobody may be looking at.
  class NewestPricesService
    include Callable

    # Symbols a run: five requests, out of the 20 a minute that all lists share.
    MOST = 100

    def initialize(assets)
      @assets = assets
      @symbols = assets.reject(&:retired?).map(&:symbol)
    end

    def call
      refresh
      quotes = Board.read(@symbols)
      @assets.to_h { |asset| [asset.id, InstrumentPrice.new(asset: asset, quote: quotes[asset.symbol])] }
    end

    private

    # Those longest without a price first, so that each one has its turn.
    def refresh
      quotes = Board.read(@symbols)
      now = Time.current
      wanted = @symbols.select { |symbol| quotes[symbol] ? quotes[symbol].stale?(now) : Board.expected?(symbol) }
      oldest = wanted.sort_by { |symbol| quotes[symbol]&.fetched_at.to_f }.first(MOST)
      RefreshLiveQuotesJob.perform_now(oldest) if Board.expected?(*oldest)
    end
  end
end
