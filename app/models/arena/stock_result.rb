# frozen_string_literal: true

module Arena
  # What a ready-made strategy made on one US stock over ten years, next to holding the stock.
  class StockResult < ApplicationRecord
    include LevelWithHolding
    include WeeklyResult

    YEARS = 10
    WARM_UP = 1.year # of earlier prices, so that every strategy can trade from the first day
    FILE_COLUMNS = { "closed_trades" => :closed_trades_count, "winning_trades" => :winning_trades_count,
                     "days_invested_pct" => :days_invested_pct, "worst_drop_pct" => :max_drawdown_pct,
                     "holding_worst_drop_pct" => :holding_max_drawdown_pct,
                     "holding_final_amount" => :holding_value }.freeze

    # The share that beat_holding? is true of.
    BEAT_PCT = Arel.sql("AVG((ROUND(final_value) > ROUND(holding_value))::int) * 100")

    # With the values of their chart, which rows stored by an older version lack.
    scope :drawn, -> { where.not(month_end_values: []) }
    scope :same_fall_due, lambda {
      where(same_fall_share_pct: nil)
        .where("holding_max_drawdown_pct < 0 AND max_drawdown_pct > holding_max_drawdown_pct")
    }

    # Read like a Backtest on a single asset, whose series are the end of each month.
    alias_attribute :ends_on, :data_through
    alias_attribute :benchmark_symbol, :example_symbol
    alias_attribute :benchmark_value, :holding_value
    alias_attribute :benchmark_max_drawdown_pct, :holding_max_drawdown_pct

    # The days a test covers today; nil without prices.
    def self.window
      newest = UniverseService.newest_price_date
      newest && ((newest - YEARS.years)..newest)
    end

    # Every stock priced in dollars that has traded since before the window, and still does.
    def self.stocks(days = window)
      return Asset.none if days.nil?

      bars = Assets::Value.where("asset_values.asset_id = assets.id")
      UniverseService.assets.by_type("stock").where(currency: "USD")
                     .where.not(symbol: AssetTakeover.symbols_closed_by(days.last))
                     .where(bars.where(date: ..(days.first - WARM_UP)).arel.exists)
                     .where(bars.where(date: (days.last - Quotes::MAX_STALENESS_DAYS)..).arel.exists)
    end

    def self.due_symbols = stocks.order(:id).pluck(:symbol) - complete(renewed.drawn)

    # The symbols on which every one of today's strategies has a result.
    def self.complete(results = recent)
      results.where(example_key: strategies).group(:example_symbol).having("COUNT(*) = ?", strategies.size)
             .pluck(:example_symbol)
    end

    # Nothing until most of today's stocks have their results.
    def self.tests
      tested = complete
      return none if tested.empty? || tested.size < stocks_count * ENOUGH_SHARE

      where(example_key: strategies, example_symbol: tested)
    end

    # Every Arena page that lists the studies asks for it.
    def self.stocks_count
      days = window
      Rails.cache.fetch("arena/stock_results/stocks/#{days&.last}", expires_in: 1.day) { stocks(days).count }
    end

    def self.charted = recent.drawn

    # At most an hour late, for the home page.
    def self.charted_count
      Rails.cache.fetch("arena/stock_results/charted", expires_in: 1.hour) { charted.distinct.count(:example_symbol) }
    end

    # In the order of the ready-made strategies.
    def self.file_rows = tests.in_order_of(:example_key, strategies).order(:example_symbol)

    def self.strategies = RuleTemplate.all.map(&:key)

    # Both compared as shown.
    def beat_holding? = became > holding_value.round
    def fell_less? = max_drawdown_pct > holding_max_drawdown_pct
    def lost? = became < Backtest::STAKE

    # The final amount, in percent of what holding left.
    def share_of_holding_pct = final_value * 100 / holding_value

    def equity = month_ends.zip(month_end_values)
    def benchmark = month_ends.zip(holding_month_end_values)

    # Without the average win and loss, which the study doesn't keep.
    def trade_record
      @trade_record ||= TradeRecord.new(closed_trades_count:, winning_trades_count:, days_invested_pct:,
                                        average_win_pct: nil, average_loss_pct: nil)
    end

    private

    # Counted back from the test's last day: its first one may fall on a closed day at the end of a month.
    def month_ends
      last = data_through.beginning_of_month
      ((1 - month_end_values.size)..0).map { |months| [(last >> months).end_of_month, data_through].min.iso8601 }
    end
  end
end
