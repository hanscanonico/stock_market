# frozen_string_literal: true

module Arena
  # The orders of each ready-made strategy on a single asset, and what is left of its money at any cost per order.
  class TradingCostsService
    include Callable
    include CachedRead

    # Each order moves the whole portfolio, so its cost is a factor of the final value, whatever the amount.
    # +kept+ is the product of those factors for the costs the test paid.
    TestCosts = Data.define(:key, :symbol, :orders, :years, :kept, :final_value, :holding_value) do
      def free_value = final_value / kept
      def value_at(cost_pct) = free_value * share_kept(cost_pct, orders)

      # Holding pays for one order, its purchase.
      def beat_holding_at?(cost_pct) = value_at(cost_pct).round > (holding_value * share_kept(cost_pct, 1)).round

      def lost_pct_at(cost_pct) = 100 * (1 - share_kept(cost_pct, orders))
      def orders_a_year = orders / years
      def paid_pct = 100 * (1 - (kept**(1.0 / orders)))

      private

      def share_kept(cost_pct, orders) = (1 - (cost_pct / 100.0))**orders
    end

    def initialize
      @tests = Backtest.single_asset_tests
    end

    def call
      cache_read("arena/trading_costs", @tests.renewal_fingerprint) { results }
    end

    private

    def results = @tests.order(:id).without_series.includes(:rounds).filter_map { |test| costs_of(test) }

    def costs_of(test)
      trades = test.rounds.flat_map(&:trades)
      kept = trades.reduce(1.0) { |product, trade| product * share_after(trade) }
      return if trades.empty? || test.benchmark_value.nil? || !kept.positive?

      TestCosts.new(key: test.example_key, symbol: test.example_symbol, orders: trades.size,
                    years: (test.data_through - test.starts_on) / 365.25, final_value: test.final_value.to_f,
                    kept: kept, holding_value: test.benchmark_value.to_f)
    end

    # A purchase's cash includes its fee; what a sale brings in doesn't.
    def share_after(trade)
      cash, fee = trade.values_at("cash_delta", "fee").map { |amount| amount.to_f.abs }
      trade["side"] == "buy" ? (cash - fee) / cash : cash / (cash + fee)
    end
  end
end
