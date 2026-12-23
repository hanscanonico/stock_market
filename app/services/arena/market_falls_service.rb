# frozen_string_literal: true

module Arena
  # What each ready-made strategy did in the falls of the assets it was tested on, from the tests' daily values.
  class MarketFallsService
    include Callable
    include CachedRead

    # The strategy's own changes over the days of the +fall+.
    Outcome = Data.define(:key, :symbol, :fall, :change_pct, :back_pct) do
      def fell_less? = change_pct > fall.change_pct
      def ahead? = back_pct.present? && back_pct > fall.back_pct
    end

    def initialize(at_least:, symbols: Example::ASSETS)
      @at_least = at_least
      @symbols = symbols
      @tests = Backtest.asset_examples.where(example_key: RuleTemplate.all.map(&:key), example_symbol: symbols)
    end

    def call
      renewed = @tests.order(:id).pluck(:id, :finished_at)
      cache_read("arena/market_falls", Digest::SHA256.hexdigest(renewed.to_json), @at_least) { outcomes }
    end

    private

    # One asset at a time: each test holds two values a day over ten years.
    def outcomes
      @symbols.flat_map do |symbol|
        tests = @tests.where(example_symbol: symbol).order(:id)
                      .select(:id, :example_key, :example_symbol, :equity, :benchmark).to_a
        falls = falls_of(tests)
        tests.flat_map { |test| outcomes_of(test, falls) }
      end
    end

    # The same falls for every test: one left behind by a failed renewal would see an older version of the last ones.
    def falls_of(tests)
      newest = tests.max_by { |test| test.benchmark.last&.first.to_s }
      newest ? Fall.all_in(newest.benchmark, at_least: @at_least) : []
    end

    # A test that doesn't cover the days of a fall has no outcome for it.
    def outcomes_of(test, falls)
      values = test.equity.to_h
      falls.filter_map do |fall|
        high, *others = values.values_at(*[fall.high_on, fall.low_on, fall.back_on].compact)
        next unless high && others.all?

        change_pct, back_pct = others.map { |value| Fall.change(high, value) }
        Outcome.new(key: test.example_key, symbol: test.example_symbol, fall: dated(fall), change_pct: change_pct,
                    back_pct: back_pct)
      end
    end

    def dated(fall)
      fall.with(**fall.to_h.slice(:high_on, :low_on, :back_on).compact.transform_values { |day| Date.iso8601(day) })
    end
  end
end
