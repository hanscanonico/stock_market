# frozen_string_literal: true

module Arena
  # The open positions of some rounds, in the shares and at the entry prices that today's stored closes give them.
  # See docs/adr/0024-holdings-follow-the-bars.md.
  class HoldingsService
    include Callable

    # A close that no other within a week of it comes near is a bad one, such as pence for pounds.
    CLOSES_SQL = <<~SQL.squish
      SELECT bought.id, bar.close
      FROM unnest(ARRAY[:ids]::bigint[], ARRAY[:asset_ids]::bigint[], ARRAY[:days]::date[]) AS bought(id, asset_id, day)
      JOIN asset_values bar ON bar.asset_id = bought.asset_id AND bar.date = bought.day AND bar.close > 0
      WHERE EXISTS (
        SELECT 1 FROM asset_values near
        WHERE near.asset_id = bar.asset_id AND near.date BETWEEN bar.date - 7 AND bar.date + 7 AND near.id <> bar.id
          AND near.close BETWEEN bar.close * 0.8 AND bar.close * 1.25
      )
    SQL

    def initialize(round: nil, rounds: [round])
      @rounds = rounds
    end

    # Oldest first: cash rounds per trade, so the order they are sold in counts.
    def call
      positions = Position.status_open.where(round: @rounds).includes(:asset).order(:id).to_a
      closes = closes_bought_at(positions.select { |position| follows_the_bars?(position) })
      positions.each { |position| position.restate(closes.fetch(position.id)) if closes.key?(position.id) }
    end

    private

    # A coin's close still moves after a purchase made during its day, and it has no split or dividend to follow.
    def follows_the_bars?(position)
      position.entry_priced_on && Quotes::SHARE_CATEGORIES.include?(position.asset.category)
    end

    def closes_bought_at(positions)
      return {} if positions.empty?

      Assets::Value.connection.select_rows(
        Assets::Value.sanitize_sql([CLOSES_SQL, { ids: positions.map(&:id), asset_ids: positions.map(&:asset_id),
                                                  days: positions.map(&:entry_priced_on) }])
      ).to_h { |id, close| [id, close.to_d] }
    end
  end
end
