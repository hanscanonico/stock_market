# frozen_string_literal: true

module Arena
  # What each ready-made strategy returned in each full calendar year on the assets it was tested on.
  class YearlyReturnsService
    include Callable
    include CachedRead

    # Both are { year => return in percent }, at the decimals shown.
    TestYears = Data.define(:key, :symbol, :returns, :holding)

    def initialize
      @tests = Backtest.single_asset_tests
    end

    def call
      cache_read("arena/yearly_returns", @tests.renewal_fingerprint) { Example::ASSETS.flat_map { |symbol| years_on(symbol) } }
    end

    private

    # One asset at a time: each test holds two values a day over ten years.
    def years_on(symbol)
      @tests.where(example_symbol: symbol).order(:id).select(:id, :example_key, :example_symbol, :equity, :benchmark)
            .map do |test|
        TestYears.new(key: test.example_key, symbol: symbol, returns: full_years(test.equity),
                      holding: full_years(test.benchmark))
      end
    end

    # The first year only gives the value the next one starts from, and the last isn't over.
    def full_years(points)
      closes = points.to_h { |day, value| [day.first(4).to_i, value] }.to_a
      closes.each_cons(2).to_h { |(_, base), (year, close)| [year, Backtest.return_pct(close, base)] }
            .except(closes.last&.first)
    end
  end
end
