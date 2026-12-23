# frozen_string_literal: true

module Arena
  # A user's test on a single asset among the ready-made strategies on the same one, over the days they all cover.
  class BacktestPeers
    MIN_DAYS = 365
    MIN_PEERS = 3
    COVERED = 0.9 # of the user's days: the ready-made tests start ten years ago at most

    # +example+ is nil for the user's rules and for holding.
    Row = Data.define(:kind, :example, :value, :drop)

    def self.build(backtest)
      symbol = symbol_of(backtest)
      return unless symbol && !backtest.frictionless? && backtest.status_succeeded?

      peers = new(symbol: symbol, backtest: backtest)
      peers if peers.total >= MIN_PEERS
    end

    def self.symbol_of(backtest)
      symbols = backtest.example_key? ? [] : backtest.rulebook&.symbols.to_a
      symbols.first if symbols.one? && Example::ASSETS.include?(symbols.first)
    end
    private_class_method :symbol_of

    attr_reader :symbol

    def initialize(symbol:, backtest:)
      @symbol = symbol
      @backtest = backtest
    end

    def asset_in_text = tests.first.example.asset_in_text
    def total = tests.size

    # The ready-made strategies that made more, compared at the dollar as shown.
    def ahead = rows.count { |row| row.kind == :example && row.value > own.value }

    # The user's rules come after the ones they only equal.
    def rows
      @rows ||= [*tests.map { |test| row(:example, test.equity, example: test.example) }, holding, own]
                .compact.sort_by.with_index { |row, index| [-row.value, index] }
    end

    # Whether a strategy could already hold the asset on the first day compared.
    def under_way? = [@backtest, *tests].any? { |test| test.equity.first.first < shared.begin }

    def from = Date.iso8601(shared.begin)
    def to = Date.iso8601(shared.end)

    private

    def own = @own ||= row(:own, @backtest.equity)

    # Nil if no test could follow the asset's price over all these days.
    def holding
      points = tests.map(&:benchmark).find { |series| series.any? && spans?(series) }
      row(:holding, points) if points
    end

    def spans?(points) = points.first.first <= shared.begin && points.last.first >= shared.end

    def row(kind, points, example: nil)
      base = points.first.first == shared.begin ? Backtest::STAKE : nil # with the costs of the first day
      points = points.select { |day, _| shared.cover?(day) }
      base ||= points.first.last
      Row.new(kind: kind, example: example, value: (Backtest::STAKE * points.last.last / base).round,
              drop: EquityCurve.max_drawdown_pct(points))
    end

    # ISO days, which sort as text.
    def shared
      @shared ||= begin
        series = [@backtest, *tests].map(&:equity)
        series.map { |points| points.first.first }.max..series.map { |points| points.last.first }.min
      end
    end

    def tests
      @tests ||= if days_in(@backtest.equity) < MIN_DAYS
                   []
                 else
                   Backtest.single_asset_tests.where(example_symbol: @symbol).order(:id)
                           .select(:id, :example_key, :example_symbol, :equity, :benchmark)
                           .select { |test| covers?(test.equity) }
                 end
    end

    def covers?(points)
      own_days = @backtest.equity.first.first..@backtest.equity.last.first
      days_in(points.select { |day, _| own_days.cover?(day) }) >= days_in(@backtest.equity) * COVERED
    end

    def days_in(points)
      points.empty? ? 0 : (Date.iso8601(points.last.first) - Date.iso8601(points.first.first)).to_i
    end
  end
end
