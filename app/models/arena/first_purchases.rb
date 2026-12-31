# frozen_string_literal: true

module Arena
  # A settled round beside what it would have made had its agent kept what it held at the end of its first trading
  # day, at the same closes (docs/adr/0061-first-purchases-kept.md).
  FirstPurchases = Data.define(:round, :return_pct) do
    const_set(:LATER_SQL, <<~SQL.squish)
      SELECT arena_round_id FROM arena_trades WHERE arena_round_id IN (:ids)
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
      Trade.connection.select_values(Trade.sanitize_sql([self::LATER_SQL, { ids: ids }]))
    end
    private_class_method :later_traded

    # Points that the trades after the first day added to the round's return, as the page rounds them.
    def gap = (round.return_pct - return_pct).round(2)
  end
end
