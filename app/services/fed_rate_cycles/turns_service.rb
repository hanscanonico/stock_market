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
    # Enough that the share of random groups shown stays put from one close to the next.
    DRAWS = 10_000

    # +date+: the close the clock starts from; +changes+: one per horizon, nil where the closes don't reach that far;
    # +line+: what 1 became at each session up to the last horizon; +sessions+ and +since+ run to the last close.
    Turn = Data.define(:decision, :date, :changes, :line, :sessions, :since) do
      delegate :kind, to: :decision
    end
    # +rows+: for each kind, one BesideAnyDay::Row per horizon, of the turns before the last one, the turn under way;
    # +luck+: in %, how often chance alone makes one of the +questions+ those rows test rare.
    Result = Data.define(:first_date, :as_of, :horizons, :turns, :rows, :luck, :questions)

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
      ordinary = bars.drop(first).map(&:last)
      rows = rows(turns.reject { it.decision == @turns.last }, ordinary, horizons)
      Result.new(first_date: bars[first].first, as_of: bars.last.first, horizons: horizons, turns: turns, rows: rows,
                 **luck(rows, ordinary, horizons))
    end

    def rows(turns, ordinary, horizons)
      KINDS.index_with do |kind|
        rows_beside_any_day(turns.select { it.kind == kind }.map(&:changes), ordinary, horizons,
                            fewest: FEWEST_TURNS, draws: DRAWS)
      end
    end

    def luck(rows, ordinary, horizons)
      questions = questions(rows, ordinary, horizons)
      { luck: (questions.share(random) if questions.count > 1), questions: questions.count }
    end

    # A question for each kind and horizon that the rows test against chance.
    def questions(rows, ordinary, horizons)
      sizes = rows.values.map { |kind| kind.select(&:rise_chance).to_h { |row| [row.horizon, row.cases.total] } }
      rises = MarketEvents::ManyQuestions.rises(ordinary, horizons.slice(*sizes.flat_map(&:keys)))
      MarketEvents::ManyQuestions.new(rises: rises, any: rows.fetch(:raised).to_h { [it.horizon, it.any.rise_share] },
                                      sizes: sizes)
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
