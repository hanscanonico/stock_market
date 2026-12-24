# frozen_string_literal: true

module Arena
  # Two ready-made strategies on every US stock of the weekly study: which one made more, and where.
  class StrategyPairPage
    SHOWN = 5
    LEVEL_GAP = 5 # points: a closer finish can turn around from one week's tests to the next
    # How each line of the table reads, in ArenaCompareHelper.
    METRICS = { median: :money, average: :money, beat_pct: :share, lost_pct: :share, drop: :drop,
                invested_pct: :share, closed_trades: :count, win_rate_pct: :share }.freeze

    Metric = Data.define(:name, :unit, :values)
    Group = Data.define(:name, :stocks, :shares)
    Stock = Data.define(:symbol, :name, :values)

    # The two results on one stock.
    Duel = Data.define(:symbol, :first, :second) do
      def made = [first.became, second.became]
      def holding = first.holding_value.round
      def winner = made.uniq.one? ? nil : made.index(made.max)
      def holding_ahead? = holding > made.max
      def times_held = holding / Backtest::STAKE.to_f
      def gap = made.max / made.min.to_f
    end

    # Nil until most of the stocks are tested.
    def self.build(slug)
      pair = StrategyPair.find(slug) || raise(ActiveRecord::RecordNotFound)
      results = StockResult.tests.where(example_key: pair.strategies).group_by(&:example_key)
      new(pair, *results.values_at(*pair.strategies)) if results.size == pair.strategies.size
    end

    attr_reader :pair

    delegate :name, :templates, :others, to: :pair
    delegate :starts_on, :data_through, to: :newest

    def initialize(pair, *results)
      @pair = pair
      @results = results
      @sides = results.map { |own| StrategyOnStocks.new(own) }
    end

    def stocks = duels.size

    # The share of the stocks on which each strategy made more than the other.
    def shares = @shares ||= shares_of(duels)
    def level? = shares.max - shares.min < LEVEL_GAP
    def leader = shares.index(shares.max)
    def holding_ahead_pct = duels.count(&:holding_ahead?) * 100.0 / stocks

    def metrics
      holding = @sides.first.holding
      METRICS.map do |name, unit|
        values = @sides.map { |side| side.public_send(name) }
        Metric.new(name: name, unit: unit, values: [*values, holding[name]])
      end
    end

    # By what simply holding the stock did.
    def groups
      BuyAndHoldPage::GROUPS.filter_map do |name, times|
        own = duels.select { |duel| times.cover?(duel.times_held) }
        Group.new(name: name, stocks: own.size, shares: shares_of(own)) if own.any?
      end
    end

    # For each strategy, the stocks where it made the most times what the other one did.
    def widest
      names = StrategyOnStocks.names(duels.map(&:symbol))
      [0, 1].map do |side|
        won = duels.select { |duel| duel.winner == side && names.key?(duel.symbol) }
        won.sort_by { |duel| [-duel.gap, duel.symbol] }.first(SHOWN)
           .map { |duel| Stock.new(symbol: duel.symbol, name: names[duel.symbol], values: duel.made) }
      end
    end

    private

    def newest = @newest ||= @results.first.max_by(&:data_through)

    def duels
      @duels ||= @results.flatten.group_by(&:example_symbol).map do |symbol, (first, second)|
        Duel.new(symbol: symbol, first: first, second: second)
      end
    end

    def shares_of(duels) = [0, 1].map { |side| duels.count { |duel| duel.winner == side } * 100.0 / duels.size }
  end
end
