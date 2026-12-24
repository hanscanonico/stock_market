# frozen_string_literal: true

module Arena
  # Moves the trades of a finished run on one asset to random dates (docs/adr/0028-random-dates.md).
  class RandomDatesService
    include Callable

    DRAWS = 1_000
    TIE = 1e-5 # the values on record are rounded to the cent, so equal results differ by a hair

    def initialize(backtest)
      @backtest = backtest
      @random = Random.new(backtest.id) # the same dates each time
    end

    # Nil for a run in rounds, on several assets or on one without a price at the start, with too few trades, or whose
    # trades leave no day to move them to.
    def call
      return unless @backtest.trade_record&.enough? && @backtest.universe_symbols.one? && @backtest.benchmark.any?
      return unless spare_days.positive?

      draws = Array.new(DRAWS) { gain(moved) }.sort
      low, median, high = draws.values_at(DRAWS / 20, DRAWS / 2, DRAWS * 19 / 20).map { |draw| value(draw) }
      RandomDates.new(random_beaten_pct: draws.count { |draw| own_gain - draw > TIE } * 100.0 / DRAWS,
                      random_low_value: low, random_median_value: median, random_high_value: high)
    end

    private

    # The first and last day of each holding, counted from the first day of the run.
    def spans
      @spans ||= begin
        days = @backtest.benchmark.each_with_index.to_h { |(date, _), index| [date, index] }
        trades = @backtest.rounds.flat_map(&:trades).map { |trade| days.fetch(trade["executed_on"]) }
        trades.each_slice(2).map { |bought, sold| [bought, sold || last_day] }
      end
    end

    # What holding the asset was worth: for a run on one asset, that's its benchmark.
    def logs = @logs ||= @backtest.benchmark.map { |_, value| Math.log(value) }

    def last_day = logs.size - 1
    def lengths = @lengths ||= spans.map { |from, to| to - from }
    def own_gain = @own_gain ||= gain(spans)

    # Every sale but the last is followed by a day in cash.
    def spare_days = @spare_days ||= last_day - lengths.sum - (lengths.size - 1)

    def gain(spans) = spans.sum { |from, to| logs[to] - logs[from] }

    def moved
      waits = Array.new(lengths.size) { @random.rand(0..spare_days) }.sort
      elapsed = 0
      lengths.shuffle(random: @random).zip(waits).map do |length, waited|
        from = waited + elapsed
        elapsed += length + 1
        [from, from + length]
      end
    end

    # Every trade costs the same share of what it moves, whatever its date: only the gains differ.
    def value(gain) = (@backtest.final_value * Math.exp(gain - own_gain)).round(2)
  end
end
