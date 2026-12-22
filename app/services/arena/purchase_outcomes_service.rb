# frozen_string_literal: true

module Arena
  # What each asset did after it was bought in some rounds, added up from PurchaseChanges.
  class PurchaseOutcomesService
    include Callable

    # Only a purchase whose asset has closed again since is measured. The changes are averages over those, in %.
    Row = Data.define(:asset_id, :bought, :measured, :beat, :change, :benchmark, :since)

    BY_ASSET = <<~SQL.squish
      SELECT asset_id, COUNT(*), COUNT(change - benchmark), COUNT(*) FILTER (WHERE change > benchmark),
             AVG(change) FILTER (WHERE benchmark IS NOT NULL), AVG(benchmark) FILTER (WHERE change IS NOT NULL),
             MIN(entry_date)
      FROM changes
      GROUP BY asset_id
      ORDER BY COUNT(*) DESC, asset_id
    SQL

    def initialize(round_ids:, asset_id: nil)
      @changes = PurchaseChanges.new(round_ids: round_ids, asset_id: asset_id)
    end

    def call
      @changes.rows(BY_ASSET).map { |values| Row.new(*values) }
    end
  end
end
