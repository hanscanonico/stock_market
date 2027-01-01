# frozen_string_literal: true

module Charts
  # The new members' lead on the index, month by month from a year before they joined to three years after, 0 at the
  # last close before the change: the middle one as a line, the middle half as a band. Places are in % of the box.
  class JoinGaps
    SIZE = 100.0
    MOST_LEVELS = 5
    # A point needs this many stocks, lest a handful draw the end of the line.
    FEWEST = 20
    TICKS = [-12, 0, 12, 24, 36].freeze
    BAND = [0.25, 0.75].freeze

    # +middle+, +low+ and +high+ are leads in %: what the stock became over what the index became, less 1.
    Point = Data.define(:months, :middle, :low, :high)

    # +lines+: one { months => stock growth over the index's } a stock.
    def initialize(lines)
      @points = lines.flat_map(&:keys).uniq.sort.filter_map { |months| point(months, lines.filter_map { it[months] }) }
    end

    attr_reader :points

    def middle = "M#{@points.map { place(it.months, it.middle) }.join('L')}"

    def band
      "M#{(@points.map { place(it.months, it.high) } + @points.reverse.map { place(it.months, it.low) }).join('L')}Z"
    end

    def levels
      step = scale.round_step(MOST_LEVELS)
      scale.round_values(step).map { Level.new(value: it, height: scale.height_of(it)) }
    end

    # [[months, across]]
    def names = TICKS.select { |months| @points.any? { it.months == months } }.map { [it, across(it)] }

    def across(months) = ((months - first) * SIZE / (last - first)).round(1)

    private

    def point(months, values)
      return if values.size < FEWEST

      sorted = values.sort
      low, high = BAND.map { sorted[(it * (sorted.size - 1)).round] }
      Point.new(months: months, middle: lead(Median.of(sorted)), low: lead(low), high: lead(high))
    end

    def lead(growth) = (growth - 1) * 100

    def place(months, lead) = "#{across(months)},#{scale.height_of(lead)}"

    def first = @points.first.months
    def last = @points.last.months

    def scale
      @scale ||= Scale.new([0, *@points.flat_map { [it.low, it.high] }], least: 10, height: SIZE)
    end
  end
end
