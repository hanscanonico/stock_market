# frozen_string_literal: true

module Arena
  # Carries what PurchaseOutcomesService measured on to the newest prices, for display only. See ADR 0029.
  class LivePurchases
    def initialize(assets)
      @assets = assets
      @prices = LivePrices.new { assets }
    end

    delegate :known?, :awaited?, :newest_at, :stale_symbols, :next_update, to: :@prices

    def last_close_on = @prices.benchmark&.current_price_date

    # A purchase made at the last close has no change yet, and starts from there.
    def carry_on(row)
      return row unless known? && closes.key?(row.asset_id)

      row = row.with(change: 0, benchmark: 0) if row.measured.zero? && closes[row.asset_id].first == last_close_on
      return row if row.change.nil?

      row.with(change: moved(row.change, row.asset_id), benchmark: moved(row.benchmark, @prices.benchmark.id))
    end

    private

    def moved(change, asset_id)
      ((1 + (change.to_d / 100)) * @prices.newest(asset_id).to_d / closes.fetch(asset_id).last * 100) - 100
    end

    # { asset id => [date, close] } where the measure stopped: a coin's own closes run past those of the S&P 500.
    def closes
      @closes ||= Assets::Value.where(asset_id: [*@assets.map(&:id), @prices.benchmark.id], date: ..last_close_on)
                               .where("close > 0").order(:asset_id, date: :desc)
                               .pluck(Arel.sql("DISTINCT ON (asset_id) asset_id, date, close"))
                               .to_h { |asset_id, date, close| [asset_id, [date, close]] }
    end
  end
end
