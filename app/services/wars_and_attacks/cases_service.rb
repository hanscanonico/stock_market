# frozen_string_literal: true

module WarsAndAttacks
  # What the S&P 500 did after each war or attack of WarList, from the last close before the news, beside any day
  # since the first of them (docs/adr/0063-wars-and-attacks.md).
  class CasesService
    include Callable
    include ArticleDataQueries

    SYMBOL = "^GSPC"
    # In percent: a lowest close this far under the one before counts as a deep fall.
    DEEP_FALL = -10
    FEWEST_CASES = MarketEvents::AnswerService::FEWEST_CASES

    # +low+: the change to the lowest close of the year from +date+; +back+: sessions from +date+ to the first close at
    # its level after that low. Each is nil, as a change is, where the closes don't reach that far yet.
    Case = Data.define(:event, :date, :next_date, :changes, :low, :back, :line, :line_end)
    # +chance+ tests the median change, +rise_chance+ the share higher: nil with too few cases.
    Row = Data.define(:horizon, :sessions, :cases, :any, :chance, :rise_chance)
    # Over the year after: +cases+ and +any+ are the figure named by +name+, +count+ the cases with one.
    Figure = Data.define(:name, :cases, :count, :any, :chance)
    Result = Data.define(:first_date, :as_of, :cases, :rows, :figures)

    RISE_SHARE = ->(changes) { changes.count(&:positive?) * 100.0 / changes.size }
    DEEP_SHARE = ->(lows) { lows.count { it <= DEEP_FALL } * 100.0 / lows.size }
    MEDIAN = Median.method(:of)
    private_constant :RISE_SHARE, :DEEP_SHARE, :MEDIAN

    def initialize
      @asset = Asset.find_by(symbol: SYMBOL)
    end

    def call
      cached("wars_and_attacks", [@asset], WarList::DIGEST) { compute } if @asset
    end

    private

    def compute
      bars = closes_since_last_hole(@asset).select { |_, close| close.positive? }
      starts = WarList.counted.index_with { start_of(bars, it) }.compact
      return if starts.empty?

      @closes = bars.map(&:last)
      @horizons = horizons
      @lows = lowest_sessions
      @following = next_at_least
      first = starts.values.min
      cases = starts.map { |event, session| found(event, bars, session) }
      Result.new(first_date: bars[first].first, as_of: bars.last.first, cases: cases,
                 rows: rows(cases, first), figures: figures(cases, first))
    end

    def horizons
      year = MarketEvents::Horizons.for(@asset)
      { session: 1, month: year.month, quarter: year.quarter, half: year.year / 2, year: year.year }
    end

    def start_of(bars, event)
      after = bars.bsearch_index { |date, _| !event.started_by?(date) } || bars.size
      after - 1 unless after.zero?
    end

    def found(event, bars, session)
      year = bars[session..(session + @horizons[:year])]
      Case.new(event: event, date: bars[session].first, next_date: bars[session + 1]&.first,
               changes: changes_after(bars, session, @horizons.values), low: low(session), back: back(session),
               line: year.map { |_, close| (close / @closes[session]).round(4) }, line_end: year.last.first)
    end

    def low(session)
      lowest = @lows[session]
      change_percent(@closes[session], @closes[lowest]) if lowest
    end

    def back(session)
      later = @lows[session]
      later = @following[later] while later && @closes[later] < @closes[session]
      later && (later - session)
    end

    # For each session followed by a whole year: the first of the lowest closes from it to a year later.
    def lowest_sessions
      year = @horizons[:year]
      window = []
      @closes.each_index.with_object([]) do |session, lows|
        window.pop while window.any? && @closes[window.last] > @closes[session]
        window << session
        start = session - year
        next if start.negative?

        window.shift while window.first < start
        lows[start] = window.first
      end
    end

    # For each session, the next one that closes at least as high.
    def next_at_least
      waiting = []
      @closes.each_index.with_object(Array.new(@closes.size)) do |session, following|
        following[waiting.pop] = session while waiting.any? && @closes[waiting.last] <= @closes[session]
        waiting << session
      end
    end

    def rows(cases, first)
      ordinary_closes = @closes.drop(first)
      @horizons.each_with_index.map do |(horizon, sessions), index|
        changes = cases.filter_map { it.changes[index] }
        ordinary = changes_over(ordinary_closes, sessions)
        Row.new(horizon: horizon, sessions: sessions, cases: EventOutcome.of(changes), any: EventOutcome.of(ordinary),
                chance: chance(changes, ordinary, MEDIAN), rise_chance: chance(changes, ordinary, RISE_SHARE))
      end
    end

    def figures(cases, first)
      days = (first...@closes.size).select { @lows[it] }
      lows = days.map { low(it) }
      case_lows = cases.filter_map(&:low)
      [figure(:low, case_lows, lows, MEDIAN), figure(:deep, case_lows, lows, DEEP_SHARE),
       figure(:back, cases.filter_map(&:back), days.filter_map { back(it) }, MEDIAN)]
    end

    def figure(name, values, ordinary, measure)
      Figure.new(name: name, cases: measure.call(values), count: values.size, any: measure.call(ordinary),
                 chance: chance(values, ordinary, measure))
    end

    def chance(values, ordinary, measure)
      return if values.size < FEWEST_CASES

      MarketEvents::Chance.of(values, ordinary, random: random, measure: measure)
    end

    def random = @random ||= Random.new(Zlib.crc32("#{SYMBOL}/wars-and-attacks"))
  end
end
