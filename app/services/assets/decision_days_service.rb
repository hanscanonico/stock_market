# frozen_string_literal: true

module Assets
  # How an index moved on given days and over the sessions that followed, with a bond yield beside it if asked.
  class DecisionDaysService
    include Callable
    include ArticleDataQueries

    SESSIONS_AFTER = 5

    # Changes of the index in percent, of the yield in points. Nil where the closes don't reach.
    Row = Data.define(:day, :after, :yield_change)
    Result = Data.define(:last_date, :rows, :any_day, :any_after)

    def initialize(dates:, index:, bond_yield: nil)
      @dates = dates
      @symbols = [index, bond_yield].compact
    end

    def call
      index, bond_yield = @symbols.map { |symbol| find_assets([symbol]).first }
      cached("decision_days", [index, bond_yield].compact, @dates) { compute(index, bond_yield) } if index
    end

    private

    def compute(index, bond_yield)
      from = @dates.min - START_TOLERANCE_DAYS
      @bars = closes_since_last_hole(index, from: from)
      return if @bars.size < 2

      @yields = bond_yield ? closes_between(bond_yield, from, Date.current).to_h : {}
      sessions = (1...@bars.size)
      Result.new(last_date: @bars.last.first, rows: @dates.index_with { |date| row(date) }.compact,
                 any_day: ChangeSummary.of(sessions.map { |session| day_change(session) }),
                 any_after: ChangeSummary.of(sessions.filter_map { |session| change_since(session) }))
    end

    # A decision announced on a Sunday is read on Monday's session. On a weekday, the session must be there.
    def row(date)
      session = @bars.bsearch_index { |day, _| day >= date }
      return if session.nil? || session.zero? || (date.on_weekday? && @bars[session].first != date)

      Row.new(day: day_change(session), after: change_since(session), yield_change: yield_change(session))
    end

    def day_change(session) = change_percent(@bars[session - 1].last, @bars[session].last)
    def change_since(session) = changes_after(@bars, session, [SESSIONS_AFTER]).first

    def yield_change(session)
      before, after = @bars[session - 1, 2].map { |day, _| @yields[day] }
      (after - before).round(3) if before && after
    end
  end
end
