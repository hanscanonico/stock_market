# frozen_string_literal: true

module ThenAndNow
  # Two stretches of closes laid over each other from their first session, how alike they are, and how often other
  # month-ends looked as alike (docs/adr/0057-then-and-now.md).
  class LineupService
    include Callable
    include ArticleDataQueries

    FEWEST_DRAWN = 20
    FEWEST_COMPARED = 250
    MOST_COMPARED = 2_520
    # After the newer line stops, the older one goes on as long again, and at least about three years.
    LEAST_AFTER = 750
    # Below this, two lines are not much alike, and nearly every month would look as alike.
    LEAST_COUNTED = 0.5

    Refusal = Data.define(:reason, :date) do
      def refused? = true
    end

    Line = Data.define(:symbol, :dates, :closes) do
      def sessions = closes.size - 1
      def changes = closes.map { |close| change_at(close) }
      def change_at(close) = (((close / closes.first) - 1) * 100).round(9)
      def change_on(session) = change_at(closes[session])
    end

    # +compared+ sessions of both lines give the +likeness+, or the reason there is none: :short, :long, :shared
    # (the two stretches have sessions in common) or :flat.
    Lineup = Data.define(:newer, :older, :compared, :likeness, :without_likeness, :months) do
      def refused? = false
      delegate :sessions, to: :newer
    end

    # +newer+ and +older+ are Starts, +assets+ the assets they name. +cache_as+ names a lineup that stays the same
    # until the next sync.
    def initialize(newer:, older:, assets:, cache_as: nil)
      @newer = newer
      @older = older
      @cache_as = cache_as
      @assets = assets.index_by(&:symbol)
    end

    def call
      return compute unless @cache_as

      cached("then_and_now", @assets.values, @cache_as) { compute }
    end

    private

    def compute
      newer_bars = bars(@newer.symbol)
      older_bars = same_asset? ? newer_bars : bars(@older.symbol)
      return Refusal.new(reason: :no_closes, date: nil) if newer_bars.empty? || older_bars.empty?

      newer_first = first_session(newer_bars, @newer)
      return newer_first if newer_first.is_a?(Refusal)

      older_first = first_session(older_bars, @older)
      return older_first if older_first.is_a?(Refusal)

      lineup(newer_bars, newer_first, older_bars, older_first)
    end

    def lineup(newer_bars, newer_first, older_bars, older_first)
      start = newer_bars[newer_first].first
      return Refusal.new(reason: :same, date: start) if same_asset? && newer_first == older_first

      newer_holes = holes(newer_bars)
      newer_last = last_session(newer_holes, newer_bars, newer_first)
      sessions = newer_last - newer_first
      return Refusal.new(reason: :too_short, date: start) if sessions < FEWEST_DRAWN

      older_holes = same_asset? ? newer_holes : holes(older_bars)
      older_last = [last_session(older_holes, older_bars, older_first),
                    older_first + sessions + [sessions, LEAST_AFTER].max].min
      newer = line(@newer.symbol, newer_bars[newer_first..newer_last])
      older = line(@older.symbol, older_bars[older_first..older_last])
      compared = [sessions, older.sessions].min
      excluded = (older_first..(older_first + compared) if same_asset?)
      likeness(newer, older, compared, scanned: newer_bars, holes: newer_holes, excluded: excluded,
                                       shared: excluded&.cover?(newer_first))
    end

    def likeness(newer, older, compared, scanned:, holes:, excluded:, shared:)
      target = older.closes.first(compared + 1)
      reason = without_likeness(compared, shared)
      likeness = Likeness.of(newer.closes.first(compared + 1), target) unless reason
      reason ||= :flat unless likeness
      if likeness && likeness.round(2) >= LEAST_COUNTED
        months = AlikeMonths.of(bars: scanned, target: target, threshold: likeness, year: year, holes: holes,
                                excluded: excluded)
      end
      Lineup.new(newer: newer, older: older, compared: compared, likeness: likeness, without_likeness: reason,
                 months: months)
    end

    def without_likeness(compared, shared)
      if compared < FEWEST_COMPARED then :short
      elsif compared > MOST_COMPARED then :long
      elsif shared then :shared
      end
    end

    def year = MarketEvents::Horizons.for(@assets.fetch(@newer.symbol)).year
    def same_asset? = @newer.symbol == @older.symbol
    def line(symbol, bars) = Line.new(symbol: symbol, dates: bars.map(&:first), closes: bars.map(&:last))

    def bars(symbol)
      closes_between(@assets.fetch(symbol), nil, Date.current).select { |_, close| close.positive? }
    end

    def first_session(bars, start)
      return counted_session(bars, start) if start.counted?

      session = bars.bsearch_index { |date, _| date >= start.on }
      return Refusal.new(reason: :after_last, date: bars.last.first) unless session
      return session if bars[session].first - start.on <= START_TOLERANCE_DAYS

      Refusal.new(reason: session.zero? ? :before_first : :no_close, date: bars[session].first)
    end

    def counted_session(bars, start)
      last = start.on ? bars.rindex { |date, _| date <= start.on } : bars.size - 1
      first = last.to_i - start.sessions_before
      last && first >= 0 ? first : Refusal.new(reason: :no_close, date: bars.first.first)
    end

    # The sessions that follow a hole in the imported history.
    def holes(bars)
      contiguous_segments(bars).map(&:size)[0...-1].each_with_object([]) do |size, holes|
        holes << (holes.last.to_i + size)
      end
    end

    # The last close before a hole, or the last of all.
    def last_session(holes, bars, first) = (holes.find { it > first } || bars.size) - 1
  end
end
