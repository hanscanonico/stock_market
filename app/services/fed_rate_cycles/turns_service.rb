# frozen_string_literal: true

module FedRateCycles
  # What the S&P 500 did after each turn of the Fed, from the close of the day of the decision, beside any day since the
  # first turn's (docs/adr/0067-fed-rate-cycles.md).
  class TurnsService
    include Callable
    include ArticleDataQueries
    include BesideAnyDay

    SYMBOL = "^GSPC"
    KINDS = %i[raised cut].freeze
    # Random groups say nothing of fewer turns than this.
    FEWEST_TURNS = 5

    # +date+: the close the clock starts from; +changes+: one per horizon, nil where the closes don't reach that far;
    # +line+: what 1 became at each session up to the last horizon; +sessions+ and +since+ run to the last close.
    Turn = Data.define(:decision, :date, :changes, :line, :sessions, :since) do
      delegate :kind, to: :decision
    end
    # +rows+: for each kind, one BesideAnyDay::Row per horizon.
    Result = Data.define(:first_date, :as_of, :horizons, :turns, :rows)

    def initialize(turns: FedMeetings.turns)
      @turns = turns
      @asset = Asset.find_by(symbol: SYMBOL)
    end

    def call
      cached("fed_rate_cycles", [@asset], @turns.map { [it.date, it.kind] }) { compute } if @asset
    end

    private

    def compute
      bars = closes_since_last_hole(@asset).select { |_, close| close.positive? }
      starts = @turns.index_with { |turn| start_of(bars, turn.date) }.compact
      return if starts.empty?

      horizons = horizons_of(@asset)
      turns = starts.map { |decision, session| found(decision, bars, session, horizons.values) }
      first = starts.values.min
      Result.new(first_date: bars[first].first, as_of: bars.last.first, horizons: horizons, turns: turns,
                 rows: rows(turns, bars.drop(first).map(&:last), horizons))
    end

    def rows(turns, ordinary, horizons)
      KINDS.index_with do |kind|
        rows_beside_any_day(turns.select { it.kind == kind }.map(&:changes), ordinary, horizons, fewest: FEWEST_TURNS)
      end
    end

    # The close of the day, or of the next session after days shut, but never the first of a history begun later.
    def start_of(bars, date)
      session = bars.bsearch_index { |day, _| day >= date }
      session if session && bars[session].first - date <= START_TOLERANCE_DAYS
    end

    def horizons_of(asset)
      horizons = MarketEvents::Horizons.for(asset)
      year = horizons.year
      { month: horizons.month, quarter: horizons.quarter, half: year / 2, year: year, two_years: year * 2 }
    end

    def found(decision, bars, session, horizons)
      start = bars[session].last
      line = bars[session..(session + horizons.last)].map { |_, close| (close / start).round(4) }
      Turn.new(decision: decision, date: bars[session].first, changes: changes_after(bars, session, horizons),
               line: line, sessions: bars.size - 1 - session, since: change_percent(start, bars.last.last))
    end

    def random = @random ||= Random.new(Zlib.crc32("#{SYMBOL}/fed-rate-cycles"))
  end
end
