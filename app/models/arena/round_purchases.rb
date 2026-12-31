# frozen_string_literal: true

module Arena
  # What each asset a settled round bought made or cost it, its own costs included, so that they add up to the round's
  # result. See docs/adr/0054-what-decided-a-round.md.
  class RoundPurchases
    # +result+ is what its sales brought in and settlement valued the rest at, less what it paid, in USD.
    Purchase = Data.define(:asset, :result, :spent, :fees, :first_bought_on, :held) do
      def held? = held
    end

    TRADES_SQL = <<~SQL.squish
      SELECT arena_round_id, asset_id, SUM(cash_delta), SUM(fee), SUM(-cash_delta) FILTER (WHERE side = 'buy'),
             MIN(executed_on) FILTER (WHERE side = 'buy')
      FROM arena_trades WHERE arena_round_id IN (:ids) GROUP BY arena_round_id, asset_id
    SQL

    HELD_SQL = <<~SQL.squish
      SELECT arena_round_id, asset_id, SUM(settled_usd_value), COUNT(*) - COUNT(settled_usd_value)
      FROM arena_positions WHERE arena_round_id IN (:ids) AND status = 'open' GROUP BY arena_round_id, asset_id
    SQL

    # { round => its purchases }, for the settled rounds whose every holding has the value it was settled at.
    def self.of(rounds)
      settled = rounds.select(&:status_settled?)
      held, unvalued = held_values(settled.map(&:id))
      purchases = purchases_by_round(settled.map(&:id), held)
      settled.reject { |round| unvalued.include?(round.id) }
             .index_with { |round| new(round: round, purchases: purchases.fetch(round.id, [])) }
    end

    def self.purchases_by_round(ids, held)
      trades = rows(TRADES_SQL, ids)
      assets = Asset.where(id: trades.map(&:second)).index_by(&:id)
      trades.group_by(&:first).transform_values { |rows| rows.map { |row| purchase(row, held, assets) } }
    end

    def self.held_values(ids)
      rows = rows(HELD_SQL, ids)
      [rows.to_h { |round_id, asset_id, value, _| [[round_id, asset_id], value.to_d] },
       rows.filter_map { |round_id, _, _, missing| round_id if missing.positive? }.uniq]
    end

    def self.purchase(row, held, assets)
      round_id, asset_id, cash, fees, spent, first_bought_on = row
      value = held[[round_id, asset_id]]
      Purchase.new(asset: assets.fetch(asset_id), result: cash.to_d + value.to_d, spent: spent.to_d, fees: fees.to_d,
                   first_bought_on: first_bought_on, held: !value.nil?)
    end

    def self.rows(sql, ids)
      Trade.connection.select_rows(Trade.sanitize_sql([sql, { ids: ids }]))
    end
    private_class_method :held_values, :purchases_by_round, :purchase, :rows

    attr_reader :round, :purchases

    def initialize(round:, purchases:)
      @round = round
      @purchases = purchases.sort_by { |purchase| [-purchase.result, purchase.asset.id] }
    end

    def best = purchases.first
    def worst = purchases.last
    def names_bought = purchases.size

    # Equal to its final value less its stake, to the cent of each holding's settled value.
    def result = purchases.sum(0.to_d, &:result)

    # As if the money of its best purchase had stayed in cash: the others are the same trades either way.
    def return_without_best_pct
      return unless best&.result&.positive?

      round.return_pct_at(round.final_value - best.result)
    end

    def costs_pct = round.fees_paid.to_d / round.starting_cash * 100
  end
end
