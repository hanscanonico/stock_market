# frozen_string_literal: true

module Arena
  # A round's open positions, in the shares and at the entry prices that today's stored closes give them.
  # See docs/adr/0024-holdings-follow-the-bars.md.
  class HoldingsService
    include Callable

    CLOSES_SQL = <<~SQL.squish
      SELECT bought.id, bar.close,
             (SELECT COALESCE(EXP(SUM(LN(later.stock_splits))), 1) FROM asset_values later
              WHERE later.asset_id = bar.asset_id AND later.date > bar.date AND later.stock_splits > 0)
      FROM unnest(ARRAY[:ids]::bigint[], ARRAY[:asset_ids]::bigint[], ARRAY[:days]::date[]) AS bought(id, asset_id, day)
      JOIN asset_values bar ON bar.asset_id = bought.asset_id AND bar.date = bought.day
    SQL
    # What the stored splits leave to dividends and corrections. A bar further off is a bad one.
    PLAUSIBLE = (0.5..2)

    def initialize(round:)
      @round = round
    end

    # Oldest first: cash rounds per trade, so the order they are sold in counts.
    def call
      positions = @round.positions.status_open.includes(:asset).order(:id).to_a
      closes = closes_bought_at(positions.select { |position| follows_the_bars?(position) })
      positions.each do |position|
        close, splits = closes[position.id]
        position.restate(close) if close && PLAUSIBLE.cover?(position.entry_price / close / splits)
      end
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
      ).to_h { |id, close, splits| [id, [close.to_d, splits.to_d]] }
    end
  end
end
