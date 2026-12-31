# frozen_string_literal: true

module MarketEvents
  # Every past case of an event on an asset, what followed each, and what followed any day
  # (docs/adr/0045-what-happened-next.md).
  class AnswerService
    include Callable
    include ArticleDataQueries

    # Below this, the page lists the cases without a share or a verdict.
    FEWEST_CASES = 20

    # +changes+ has one per horizon, nil where the closes don't reach it yet.
    Case = Data.define(:date, :close, :changes)
    # After the cases and after any day, over one horizon. +chance+ is nil with too few cases.
    Row = Data.define(:horizon, :sessions, :cases, :any, :chance) do
      def enough? = cases.total >= FEWEST_CASES
    end
    # +first_date+ is the first close that could be a case. The next close makes a new low or high of the year past
    # +low+ or +high+. +again+ is whether the event happened at the last close, within an episode or not.
    Result = Data.define(:first_date, :as_of, :last_close, :low, :high, :cases, :sessions_since_last, :rows,
                         :again) do
      def enough? = cases.size >= FEWEST_CASES
      def last_case = cases.last
    end

    def initialize(asset:, event:)
      @asset = asset
      @event = event
      @horizons = Horizons.for(asset)
    end

    def call
      cached("market_events", [@asset], @event.slug) { compute }
    end

    private

    def compute
      bars = closes_since_last_hole(@asset).select { |_, close| close.positive? }
      closes = bars.map(&:last)
      found = HitsService.call(event: @event, closes: closes, horizons: @horizons)
      return unless found.first

      sessions = case_sessions(found.hits)
      cases = cases(bars, sessions)
      Result.new(first_date: bars[found.first].first, as_of: bars.last.first, last_close: closes.last,
                 **year_range(closes), cases: cases, sessions_since_last: sessions.last&.then { bars.size - 1 - it },
                 rows: rows(cases, closes.drop(found.first)), again: found.hits.last)
    end

    def cases(bars, sessions)
      sessions.map { |session| Case.new(*bars[session], changes_after(bars, session, @horizons.all)) }
    end

    def year_range(closes)
      low, high = closes.last(@horizons.year - 1).minmax
      { low: low, high: high }
    end

    # One case per episode: a new one counts only a month after the last.
    def case_sessions(hits)
      sessions = hits.each_index.select { hits[it] }
      return sessions unless @event.episodic?

      sessions.each_with_object([]) do |session, found|
        found << session if found.empty? || session - found.last >= @horizons.month
      end
    end

    def rows(cases, ordinary_closes)
      random = Random.new(Zlib.crc32("#{@asset.symbol}/#{@event.slug}"))
      @horizons.to_h.each_with_index.map do |(horizon, sessions), index|
        changes = cases.filter_map { |found| found.changes[index] }
        ordinary = changes_over(ordinary_closes, sessions)
        after, any = [changes, ordinary].map { EventOutcome.of(it) }
        if changes.size >= FEWEST_CASES
          chance = Chance.of(changes, ordinary, random: random, median: after.change, ordinary_median: any.change)
        end
        Row.new(horizon: horizon, sessions: sessions, cases: after, any: any, chance: chance)
      end
    end
  end
end
