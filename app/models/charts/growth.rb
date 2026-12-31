# frozen_string_literal: true

module Charts
  # What a sum became over the years in a few ways, each a line. Places are in % of the box, on a logarithmic scale:
  # the same height is the same growth, whatever the amount.
  class Growth
    SIZE = 100.0
    LEVELS = 3..6
    MOST_READINGS = 150
    # Round amounts are these times a power of ten: the first that give LEVELS of them, or else the most below that.
    ROUND_DIGITS = [[1, 2, 5], [1, 1.5r, 2, 3, 5, 7], [1, 3], [1]].freeze

    Reading = Data.define(:date, :amounts, :across)

    delegate :years, to: :axis

    # [[date, [amount, that of the next line]]], the oldest first, from the sum that every line starts with.
    def initialize(rows)
      @rows = rows
    end

    # One SVG path each.
    def lines
      places = @rows.map { |date, _| axis.across(date) }
      @rows.map(&:last).transpose.map do |amounts|
        "M#{places.zip(amounts).map { |across, amount| "#{across},#{height_of(amount)}" }.join(' ')}"
      end
    end

    # The first row, then one every few rows up to the last one.
    def readings
      first, *later = @rows
      step = (later.size / MOST_READINGS.to_f).ceil
      [first, *later.reverse.each_slice(step).map(&:first).reverse]
        .map { |date, amounts| Reading.new(date: date, amounts: amounts, across: axis.across(date)) }
    end

    # The first sum is marked: it grew above its line and shrank below.
    def levels
      round_amounts.map { |value| Level.new(value: value, height: height_of(value), marked: value == first_sum) }
    end

    private

    def round_amounts
      lowest, highest = amounts.minmax
      powers = (Math.log10(lowest).floor..Math.log10(highest)).map { |power| 10**power }
      choices = ROUND_DIGITS.map do |digits|
        powers.product(digits).map { |power, digit| power * digit }.grep(lowest..highest).select { (it % 1).zero? }
      end
      choices.find { LEVELS.cover?(it.size) } || choices.select { it.size <= LEVELS.max }.max_by(&:size) || choices.last
    end

    def first_sum = @rows.first.last.first
    def amounts = @rows.flat_map(&:last)
    def height_of(amount) = scale.height_of(Math.log10(amount))
    def axis = @axis ||= TimeAxis.new(@rows.first.first, @rows.last.first)
    def scale = @scale ||= Scale.new(amounts.map { Math.log10(it) }, least: 0, height: SIZE)
  end
end
