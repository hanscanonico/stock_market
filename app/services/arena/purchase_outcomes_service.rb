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
      %s
      GROUP BY asset_id
      ORDER BY COUNT(*) DESC, asset_id
    SQL

    STILL_HELD = "WHERE exit_date IS NULL"

    def initialize(round_ids:, asset_id: nil, still_held: false)
      @still_held = still_held
      @changes = PurchaseChanges.new(round_ids: round_ids, asset_id: asset_id)
    end

    def call
      @changes.rows(format(BY_ASSET, (STILL_HELD if @still_held))).map { |values| Row.new(*values) }
    end
  end
end
