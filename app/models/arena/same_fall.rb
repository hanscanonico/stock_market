# frozen_string_literal: true

module Arena
  # A plain mix of a benchmark and cash that fell as much as a strategy did: docs/adr/0062-a-mix-that-fell-as-much.md.
  class SameFall
    # Each halving of the share halves the gap: 20 of them leave it within a ten-thousandth of a point.
    HALVINGS = 20
    # The mix's worst fall, in points from the strategy's: continuity guarantees it, this checks it.
    CLOSE_ENOUGH = 0.5

    Mix = Data.define(:share_pct, :points) do
      include MeasuredCurve

      # Whole, and never all or nothing, which a sentence about holding some of it would contradict.
      def shown_share_pct = share_pct.round.clamp(1, 99)

      # From the series' own first value, which need not be a test's stake.
      def return_pct = Backtest.return_pct(final_value, points.first.last)
      def annual_return_pct = EquityCurve.annual_return_pct(points, stake: points.first.last)
    end

    # A benchmark read once: its closes as floats, and the days after which a new year begins.
    Path = Data.define(:days, :closes, :year_ends) do
      def self.of(benchmark)
        days = benchmark.map(&:first)
        years = days.map { |day| day.to_s.first(4) }
        new(days: days, closes: benchmark.map { |_, close| Float(close) },
            year_ends: years.each_cons(2).map { |year, following| year != following })
      end

      # What the mix is worth each day, back to +share_pct+ of the benchmark at the first close of each year.
      def each_value(share_pct)
        share = share_pct.to_f / 100
        value = closes.first
        held = value * share
        cash = value - held
        yield 0, value
        (1...closes.size).each do |index|
          held *= closes[index] / closes[index - 1]
          value = held + cash
          yield index, value
          next unless year_ends[index - 1]

          held = value * share
          cash = value - held
        end
      end

      def mix(share_pct)
        points = []
        each_value(share_pct) { |index, value| points << [days[index], value] }
        Mix.new(share_pct: share_pct, points: points)
      end
    end

    def self.mix(benchmark, share_pct:) = Path.of(benchmark).mix(share_pct)

    # :ahead, :level or :behind beside the mix that fell as much, as a page shows the falls and compares the amounts:
    # nil unless the strategy made less than holding and fell less.
    def self.verdict(value:, held_value:, fall_pct:, held_fall_pct:, mix_value:, days:)
      return unless [value, held_value, fall_pct, held_fall_pct, mix_value].all?

      fall, held_fall = [fall_pct, held_fall_pct].map { |pct| pct.abs.round }
      return unless fall.positive? && fall < held_fall
      return unless LevelWithHolding.compare(value, held_value, days: days) == :behind

      LevelWithHolding.compare(value, mix_value, days: days)
    end

    # +fall_pct+ is the strategy's worst fall, negative, and +benchmark+ what the same stake became in the benchmark,
    # over the same days.
    def initialize(fall_pct:, benchmark:)
      @fall_pct = fall_pct
      @path = Path.of(benchmark) if benchmark.size > 1
    end

    # Nil when the strategy fell as much as the benchmark or more, as matching it would take borrowed money.
    def mix
      return @mix if defined?(@mix)

      @mix = (found if comparable?)
    end

    # As a test stores them.
    def columns = { same_fall_share_pct: mix&.share_pct, same_fall_value: mix&.final_value&.round(2) }

    private

    def comparable?
      return false if @fall_pct.nil? || @path.nil?

      # Rounded as the tests store it, so that a test the due scopes pick always gets its mix.
      held_fall = deepest_fall(100).round(2)
      held_fall.negative? && @fall_pct > held_fall
    end

    def found
      low = 0.0
      high = 100.0
      HALVINGS.times do
        middle = (low + high) / 2
        deepest_fall(middle) < @fall_pct ? high = middle : low = middle
      end
      mix = @path.mix(low.round(4))
      mix if (mix.max_drawdown - @fall_pct).abs <= CLOSE_ENOUGH
    end

    # Unrounded, unlike EquityCurve.max_drawdown_pct, so that the halving can go below a hundredth of a point.
    def deepest_fall(share_pct)
      peak = -Float::INFINITY
      deepest = 0.0
      @path.each_value(share_pct) do |_index, value|
        peak = value if value > peak
        fall = ((value / peak) - 1) * 100
        deepest = fall if fall < deepest
      end
      deepest
    end
  end
end
