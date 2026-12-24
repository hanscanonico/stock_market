# frozen_string_literal: true

module Arena
  # What purchases still held in open rounds have done up to the newest prices, for display only. See ADR 0029.
  class LivePurchases
    # Averages over the purchases of an asset, in %.
    Changes = Data.define(:change, :benchmark)

    # The mean of newest / paid is newest times the mean of 1 / paid.
    PAID = <<~SQL.squish
      SELECT asset_id, AVG(1 / paid), AVG(1 / index_paid) FROM changes
      WHERE exit_date IS NULL AND index_paid IS NOT NULL GROUP BY asset_id
    SQL

    def initialize(rounds:, assets:)
      @rounds = rounds
      @prices = LivePrices.new { assets }
    end

    delegate :known?, :awaited?, :newest_at, :stale_symbols, :next_update, to: :@prices

    def last_close_on = @prices.benchmark&.current_price_date

    # Nil for an asset without a price newer than the closes: the index must not go on alone.
    def changes(asset)
      return unless known? && inverses.key?(asset.id) && @prices.moved?(asset.id)

      share, index = inverses.fetch(asset.id)
      Changes.new(change: since_paid(asset.id, share), benchmark: since_paid(@prices.benchmark.id, index))
    end

    private

    def since_paid(asset_id, inverse) = (@prices.newest(asset_id).to_d * inverse * 100) - 100

    # { asset id => the mean of 1 / its close and of 1 / that of the S&P 500 at each purchase }
    def inverses
      @inverses ||= PurchaseChanges.new(round_ids: @rounds.map(&:id)).rows(PAID)
                                   .to_h { |asset_id, *means| [asset_id, means] }
    end
  end
end
