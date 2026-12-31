# frozen_string_literal: true

module Assets
  # The sessions around the turn of each month, the last one and the first three of the next, against all the others.
  class MonthTurnsService
    include Callable
    include ArticleDataQueries
    include PeriodCloses

    FIRST_SESSIONS = 3

    # Daily changes in percent, how widely they spread, and what they add up to once compounded.
    Sessions = Data.define(:count, :average, :rise_share, :spread, :total)
    # +label+ is a year, the first year of a decade, or nil for the whole history.
    Period = Data.define(:label, :turns, :others)
    # +last_date+ is that of the last finished month, and +as_of+ that of the newest close.
    Result = Data.define(:last_date, :overall, :decades, :years, :as_of, :next_turn, :under_way)

    def initialize(symbol:, from: nil, to: nil)
      @symbol = symbol
      @from = from
      @to = to
    end

    def call
      asset = find_assets([@symbol]).first
      cached("month_turns", [asset], @symbol, @from, @to) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @changes = daily_changes(asset)
      return if @changes.empty?

      by_year = @changes.group_by { |date, _| date.year }
      by_decade = @changes.group_by { |date, _| date.year.floor(-1) }
      Result.new(last_date: @changes.last.first, overall: period(nil, @changes),
                 decades: by_decade.map { |label, changes| period(label, changes) },
                 years: by_year.map { |label, changes| period(label, changes) }, **newest_turn)
    end

    def newest_turn
      as_of = @bars.last.first
      turn = SessionWindow.month_turn(@symbol, as_of)
      { as_of: as_of, next_turn: turn, under_way: turn&.under_way(@bars) }
    end

    def daily_changes(asset)
      months = finished_months(asset)
      @turns = months.flat_map { |month| [*month.first(FIRST_SESSIONS), month.last].map(&:first) }.to_set
      changes = months.flatten(1).each_cons(2).map do |(_, before), (date, close)|
        [date, change_percent(before, close)]
      end
      changes.select { |date, _| (@from..@to).cover?(date) }
    end

    def finished_months(asset)
      @bars = closes_since_last_hole(asset, from: @from && (@from - START_TOLERANCE_DAYS))
      last_date, = period_closes(@bars, :month).last
      finished = @bars.take_while { |date, _| last_date && date <= last_date }
      finished.slice_when { |(before, _), (after, _)| before.month != after.month }.to_a
    end

    def period(label, changes)
      turns, others = changes.partition { |date, _| @turns.include?(date) }
      Period.new(label: label, turns: sessions(turns.map(&:last)), others: sessions(others.map(&:last)))
    end

    def sessions(changes)
      summary = ChangeSummary.of(changes)
      Sessions.new(count: summary.total, average: summary.average, rise_share: summary.rise_share,
                   spread: ChangeSummary.spread(changes),
                   total: (changes.reduce(1.0) { |growth, change| growth * (1 + (change / 100)) } - 1) * 100)
    end
  end
end
