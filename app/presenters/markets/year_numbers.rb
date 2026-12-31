# frozen_string_literal: true

module Markets
  # The figures that tell a year, each taken from the page it links to, beside a usual year where it has one.
  class YearNumbers
    WITH_DIVIDENDS = "^SP500TR"
    BIG_MOVE = Assets::DailyMovesService::YEARLY_SIZES.first
    # Before February, too little of a year under way has happened.
    FIRST_MONTH = 2
    # The first full year of the 500-stock index, the one the pages of falls and of daily moves start from.
    USUAL_SINCE = Extremes::IndexPage::SP500_FROM.year + 1

    # Read from the rows the page shows, so at current prices in a year under way, like them.
    LIVE_SYMBOLS = [*Ranking::SYMBOLS, *PeriodService::GROUPS[:sectors], "^GSPC", WITH_DIVIDENDS].uniq.freeze

    # The average or the middle of the full +years+ (a Range), or Claude's place against the monkeys.
    Usual = Data.define(:value, :years)
    # A Float in +figures+ is a change in %, an Integer a count, a String the symbol of a market.
    Number = Data.define(:key, :figures, :usual) do
      def initialize(usual: nil, **) = super
    end

    attr_reader :year, :last_date

    # Nil for a year under way that hasn't reached February. +finished+ is the page's, +live+ its current prices.
    def self.build(year:, groups:, finished:, live: false)
      us_stocks = groups.find { |group| group.key == :us_stocks }
      return unless us_stocks && (finished || us_stocks.last_date.month >= FIRST_MONTH)

      new(year: year, groups: groups, finished: finished, live: live, last_date: us_stocks.last_date)
    end

    def initialize(year:, groups:, finished:, live:, last_date:)
      @year = year
      @groups = groups
      @page_finished = finished
      @live = live
      @last_date = last_date
    end

    # Once every market it ranks has the year's last close, not only most US stocks.
    def finished?
      return @finished if defined?(@finished)

      @finished = @page_finished && rows_final?
    end

    def live? = @live

    def numbers
      @numbers ||= [with_dividends, records, fall, *days, big_moves, markets, sectors, forecast, claude].compact
    end

    private

    def with_dividends
      row = row(WITH_DIVIDENDS)
      return unless row

      Number.new(key: :with_dividends, figures: { change: row.change }, usual: usual_with_dividends)
    end

    # Like the other usual years, without the newest one, which can be under way.
    def usual_with_dividends
      returns = Articles::CalendarReturnsService.call(symbol: WITH_DIVIDENDS) or return
      newest = returns.rows.map(&:year).max
      full = returns.full_years.reject { |found| found.year == newest }
      usual(ChangeSummary.of(full.map(&:change)).average, Range.new(*full.map(&:year).minmax)) if full.any?
    end

    def records
      index = RecordHighs::IndexPage.build.sp500_index
      count = index&.records_in(year)
      return unless count

      since = [USUAL_SINCE, index.counted_from.year].max
      Number.new(key: :records, figures: { count: count },
                 usual: usual(index.average_records(since)&.round, since..(index.last_date.year - 1)))
    end

    def fall
      index = YearlyFalls::IndexPage.build.sp500_index
      found = index && index.result.years[year]
      return unless found&.from

      Number.new(key: :fall, figures: { change: found.fall, from: found.from, to: found.to },
                 usual: usual(index.median_fall, Range.new(*index.full_years.keys.minmax)))
    end

    def days
      extremes = Extremes::IndexPage.build.sp500_index&.days_of(year)
      { best_day: extremes&.best&.first, worst_day: extremes&.worst&.first }.filter_map do |key, move|
        Number.new(key: key, figures: { change: move.change, date: move.date }) if move
      end
    end

    def big_moves
      index = DailyMoves::IndexPage.build.sp500_index
      sizes = index&.years&.[](year)
      return unless sizes

      Number.new(key: :big_moves, figures: { count: sizes.fetch(BIG_MOVE).total },
                 usual: usual(index.usual(BIG_MOVE)&.round, index.full_years_span))
    end

    def markets
      rows = Ranking.new(@groups).rows
      pair(:markets, rows.first, rows.last) if rows.many?
    end

    def sectors
      rows = rows_of(:sectors)
      pair(:sectors, rows.first, rows.last) if rows.many?
    end

    def forecast
      found = WallStreetForecasts::IndexPage.build.years.find { |row| row.year == year }
      index = row("^GSPC")
      Number.new(key: :forecast, figures: { said: found.said, change: index.change }) if found && index
    end

    def claude
      tally = Arena::ClaudePage.build.claude_in(year)
      return unless tally

      Number.new(key: :claude, figures: { beaten: tally.beaten, finished: tally.finished },
                 usual: usual(tally.monkeys, nil))
    end

    def pair(key, best, worst)
      Number.new(key: key, figures: { best: best.symbol, best_change: best.change, worst: worst.symbol,
                                      worst_change: worst.change })
    end

    def usual(value, years) = (Usual.new(value: value, years: years) if value)

    def group(key) = @groups.find { |found| found.key == key }
    def row(symbol) = @groups.flat_map(&:rows).find { |found| found.symbol == symbol }

    # A market closed on the year's last session, or that stopped trading, is final once US stocks trade the next year.
    def rows_final?
      session = Assets::UsSession.new.date
      return true if session.nil? || session.year > year

      ranked = Ranking.new(@groups).rows + rows_of(:sectors)
      coins = rows_of(:crypto).map(&:symbol)
      ranked.all? { |row| row.last_date >= (coins.include?(row.symbol) ? Date.new(year).end_of_year : session) }
    end

    def rows_of(key) = group(key)&.rows || []
  end
end
