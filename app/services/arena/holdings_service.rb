# frozen_string_literal: true

module Arena
  # The open positions of some rounds, in the shares and at the entry prices that today's stored closes give them.
  # See docs/adr/0024-holdings-follow-the-bars.md.
  class HoldingsService
    include Callable

    # A close that no other within a week of it comes near is a bad one, such as pence for pounds.
    CLOSES_SQL = <<~SQL.squish
      SELECT bought.i, bar.close
      FROM unnest(ARRAY[:asset_ids]::bigint[], ARRAY[:days]::date[]) WITH ORDINALITY AS bought(asset_id, day, i)
      JOIN asset_values bar ON bar.asset_id = bought.asset_id AND bar.date = bought.day AND bar.close > 0
      WHERE EXISTS (
        SELECT 1 FROM asset_values near
        WHERE near.asset_id = bar.asset_id AND near.date BETWEEN bar.date - 7 AND bar.date + 7 AND near.id <> bar.id
          AND near.close BETWEEN bar.close * 0.8 AND bar.close * 1.25
      )
    SQL

    # Any positions, saved or not, restated in place.
    def self.restate(positions)
      bought = positions.select { |position| follows_the_bars?(position) }
      closes = closes_bought_at(bought)
      bought.each_with_index { |position, i| position.restate(closes.fetch(i)) if closes.key?(i) }
      positions
    end

    # A coin's close still moves after a purchase made during its day, and it has no split or dividend to follow.
    def self.follows_the_bars?(position)
      position.entry_priced_on && Quotes::SHARE_CATEGORIES.include?(position.asset.category)
    end

    def self.closes_bought_at(positions)
      return {} if positions.empty?

      Assets::Value.connection.select_rows(
        Assets::Value.sanitize_sql([CLOSES_SQL, { asset_ids: positions.map(&:asset_id),
                                                  days: positions.map(&:entry_priced_on) }])
      ).to_h { |i, close| [i - 1, close.to_d] }
    end
    private_class_method :follows_the_bars?, :closes_bought_at

    def initialize(round: nil, rounds: [round])
      @rounds = rounds
    end

    # Oldest first: cash rounds per trade, so the order they are sold in counts.
    def call
      self.class.restate(Position.status_open.where(round: @rounds).includes(:asset).order(:id).to_a)
    end
  end
end
