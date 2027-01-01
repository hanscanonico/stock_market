# frozen_string_literal: true

module Arena
  # A settled round beside what it would have made had its agent kept what it held at the end of its first trading
  # day, at the same closes (docs/adr/0061-first-purchases-kept.md).
  FirstPurchases = Data.define(:round, :return_pct) do
    # A takeover's cash payment is the deal's, not a trade of the agent (docs/adr/0016-cash-takeovers.md).
    const_set(:LATER_SQL, <<~SQL.squish)
      SELECT arena_round_id FROM arena_trades trade WHERE arena_round_id IN (:ids)
      AND NOT EXISTS (
        SELECT 1 FROM unnest(ARRAY[:deal_assets]::bigint[], ARRAY[:deal_days]::date[]) AS deal(asset_id, closed_on)
        WHERE trade.side = 'sell' AND trade.asset_id = deal.asset_id AND trade.executed_on >= deal.closed_on
      )
      GROUP BY arena_round_id HAVING MIN(executed_on) < MAX(executed_on)
    SQL

    # { round => its first purchases }, for the valued rounds that traded after their first day.
    def self.of(rounds)
      valued = rounds.select(&:kept_value)
      later = later_traded(valued.map(&:id))
      valued.select { |round| later.include?(round.id) }
            .index_with { |round| new(round: round, return_pct: round.return_pct_at(round.kept_value)) }
    end

    def self.later_traded(ids)
      deals = Asset.where(symbol: AssetTakeover::REGISTRY.keys).pluck(:id, :symbol)
      days = deals.map { |_, symbol| AssetTakeover::REGISTRY.fetch(symbol).closed_on }
      Trade.connection.select_values(
        Trade.sanitize_sql([self::LATER_SQL, { ids: ids, deal_assets: deals.map(&:first), deal_days: days }])
      )
    end
    private_class_method :later_traded

    # Points that the trades after the first day added to the round's return, as the page rounds them.
    def gap = (round.return_pct - return_pct).round(2)
  end
end
