# frozen_string_literal: true

module Charts
  # Earlier stocks from their first close, across the sessions since, as two bands with their middle one, and the one
  # chosen. Places are in % of the box, on a logarithmic scale: the same height is the same growth.
  class Ages
    SIZE = 100.0
    MOST_POINTS = 52
    # Shares of the earlier stocks: the pale band holds the middle 80%, the darker one the middle half.
    OUTER = [0.1, 0.9].freeze
    INNER = [0.25, 0.75].freeze
    MOST_LEVELS = 6
    # What 1 became, as round levels: the finer ones while few enough fit.
    FINE_LEVELS = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 4, 5, 7, 10].freeze
    COARSE_LEVELS = [0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50, 100].freeze
    TICKS = 4

    Reading = Data.define(:session, :chosen, :middle, :across)
    # The earlier stocks above and below the pale band at the last session drawn.
    Outside = Data.define(:session, :above, :below)

    # Lines are what 1 became at each session from the first close, up to +window+ sessions.
    def initialize(window:, others:, chosen:)
      @window = window
      @others = others.map { it.first(window + 1) }
      @chosen = chosen.first(window + 1)
      @columns = {}
    end

    def outer = band(*OUTER)
    def inner = band(*INNER)
    def middle = path(middle_line)
    def chosen = path(@chosen)

    def outside
      values = column(last)
      low, high = OUTER.map { share_of(values, it) }
      Outside.new(session: last, above: values.count { it > high }, below: values.count { it < low })
    end

    def levels
      fine, coarse = [FINE_LEVELS, COARSE_LEVELS].map { |values| values.select { in_box?(it) } }
      (fine.size <= MOST_LEVELS ? fine : coarse).map { Level.new(value: it, height: height_of(it), marked: it == 1) }
    end

    # [[sessions, across]]
    def names = (0..TICKS).map { |tick| (@window * tick / TICKS.to_f).round }.map { [it, across(it)] }

    # Up to the last session of the one chosen.
    def readings
      sessions(@chosen.size - 1).map do |session|
        Reading.new(session: session, chosen: @chosen[session], middle: middle_line[session], across: across(session))
      end
    end

    private

    # The last session at which an earlier stock is drawn.
    def last = @last ||= @others.map(&:size).max - 1
    def middle_line = @middle_line ||= (0..last).map { Median.of(column(it)) }
    def column(session) = @columns[session] ||= @others.filter_map { it[session] }.sort
    def share_of(sorted, share) = sorted[(share * (sorted.size - 1)).round]

    def band(low, high)
      edge = ->(share) { sessions(last).map { |session| point(session, share_of(column(session), share)) } }
      "M#{(edge.call(high) + edge.call(low).reverse).join('L')}Z"
    end

    def path(line) = "M#{sessions(line.size - 1).map { point(it, line[it]) }.join('L')}"
    def point(session, growth) = "#{across(session)},#{height_of(growth)}"

    # Every few sessions, and the last one.
    def sessions(last) = [*(0..last).step(step), last].uniq
    def step = (@window / MOST_POINTS.to_f).ceil
    def across(session) = (session * SIZE / @window).round(1)
    def height_of(growth) = scale.height_of(Math.log10(growth))
    def in_box?(growth) = (0..SIZE).cover?(height_of(growth))

    # The pale band at the last session drawn sets the box, with the middle one and the one chosen.
    def scale
      @scale ||= begin
        kept = OUTER.map { share_of(column(last), it) }
        Scale.new([1, *kept, *middle_line, *@chosen].map { Math.log10(it) }, least: 0.1, height: SIZE)
      end
    end
  end
end
