# frozen_string_literal: true

module Charts
  # Stocks from their first close, across the sessions since: pale lines for the others, the middle one and the one
  # chosen. Places are in % of the box, on a logarithmic scale: the same height is the same growth.
  class Ages
    SIZE = 100.0
    MOST_POINTS = 52
    # The box holds the middle of the pale lines; the furthest leave it.
    KEPT = [0.1, 0.9].freeze
    MOST_LEVELS = 6
    # What 1 became, as round levels: the finer ones while few enough fit.
    FINE_LEVELS = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4, 5, 7, 10].freeze
    COARSE_LEVELS = [0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50, 100].freeze
    TICKS = 4

    Reading = Data.define(:session, :chosen, :middle, :across)

    # Lines are what 1 became at each session from the first close, up to +window+ sessions.
    def initialize(window:, others:, middle:, chosen:)
      @window = window
      @others = others.map { it.first(window + 1) }
      @middle = middle.first(window + 1)
      @chosen = chosen.first(window + 1)
    end

    def others = @others.map { path(it) }.join
    def middle = path(@middle)
    def chosen = path(@chosen)

    def levels
      fine, coarse = [FINE_LEVELS, COARSE_LEVELS].map { |values| values.select { in_box?(it) } }
      (fine.size <= MOST_LEVELS ? fine : coarse).map { Level.new(value: it, height: height_of(it), marked: it == 1) }
    end

    # [[sessions, across]]
    def names = (0..TICKS).map { |tick| (@window * tick / TICKS.to_f).round }.map { [it, across(it)] }

    # Up to the last session of the one chosen.
    def readings
      sessions(@chosen.size - 1).map do |session|
        Reading.new(session: session, chosen: @chosen[session], middle: @middle[session], across: across(session))
      end
    end

    private

    def path(line)
      "M#{sessions(line.size - 1).map { |session| "#{across(session)},#{height_of(line[session])}" }.join('L')}"
    end

    # Every few sessions, and the last one.
    def sessions(last) = [*(0..last).step(step), last].uniq
    def step = (@window / MOST_POINTS.to_f).ceil
    def across(session) = (session * SIZE / @window).round(1)
    def height_of(growth) = scale.height_of(Math.log10(growth))
    def in_box?(growth) = (0..SIZE).cover?(height_of(growth))

    def scale
      @scale ||= begin
        spread = @others.flatten.sort
        kept = KEPT.filter_map { |share| spread[(share * (spread.size - 1)).round] }
        Scale.new([1, *kept, *@middle, *@chosen].map { Math.log10(it) }, least: 0.1, height: SIZE)
      end
    end
  end
end
