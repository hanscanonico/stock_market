# frozen_string_literal: true

module Arena
  # A round's open positions, restated from the bars stored today: docs/adr/0024-holdings-follow-the-bars.md.
  # Nothing is saved, so asking again never applies a split twice.
  class HoldingsService
    include Callable

    CLOSES_SQL = <<~SQL.squish
      SELECT bought.position_id, bar.close
      FROM unnest(ARRAY[:ids]::bigint[], ARRAY[:asset_ids]::bigint[], ARRAY[:days]::date[])
             AS bought(position_id, asset_id, day)
      CROSS JOIN LATERAL (
        SELECT close FROM asset_values WHERE asset_id = bought.asset_id AND date <= bought.day AND close > 0
        ORDER BY date DESC LIMIT 1
      ) bar
    SQL

    def initialize(round:)
      @round = round
    end

    # Oldest first: cash rounds per trade, so the order they are sold in counts.
    def call
      positions = @round.positions.status_open.includes(:asset).order(:id).to_a
      shares = positions.select { |position| Quotes::SHARE_CATEGORIES.include?(position.asset.category) }
      closes = closes_when_bought(shares)
      shares.each { |position| position.restate(closes.fetch(position.id)) if closes.key?(position.id) }
      positions
    end

    private

    def closes_when_bought(positions)
      return {} if positions.empty?

      Assets::Value.connection.select_rows(
        Assets::Value.sanitize_sql([CLOSES_SQL, { ids: positions.map(&:id), asset_ids: positions.map(&:asset_id),
                                                  days: positions.map { |pos| PricedDay.for(pos.entry_date) } }])
      ).to_h { |id, close| [id, close.to_d] }
    end
  end
end
