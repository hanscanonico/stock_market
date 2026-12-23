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
      @tests = Backtest.asset_examples.where(example_key: RuleTemplate.all.map(&:key), example_symbol: symbols)
    end

    def call
      renewed = @tests.order(:id).pluck(:id, :finished_at)
      cache_read("arena/market_falls", Digest::SHA256.hexdigest(renewed.to_json), @at_least) { outcomes }
    end

    private

    def outcomes
      @tests.select(:id, :example_key, :example_symbol, :equity, :benchmark).find_each(batch_size: 10)
            .flat_map { |test| outcomes_of(test) }
    end

    def outcomes_of(test)
      values = test.equity.to_h
      Fall.all_in(test.benchmark, at_least: @at_least).filter_map do |fall|
        high, low, back = values.values_at(fall.high_on, fall.low_on, fall.back_on)
        next unless high && low

        Outcome.new(key: test.example_key, symbol: test.example_symbol, fall: dated(fall),
                    change_pct: Fall.change(high, low), back_pct: (Fall.change(high, back) if back))
      end
    end

    def dated(fall)
      fall.with(**fall.to_h.slice(:high_on, :low_on, :back_on).compact.transform_values { |day| Date.iso8601(day) })
    end
  end
end
