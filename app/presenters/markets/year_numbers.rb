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

    # The average or the middle of the full years since +since+, or Claude's place against the monkeys.
    Usual = Data.define(:value, :since)
    # A Float in +figures+ is a change in %, an Integer a count, a String the symbol of a market.
    Number = Data.define(:key, :figures, :usual) do
      def initialize(usual: nil, **) = super
    end

    attr_reader :year, :last_date

    # Nil for a year under way that hasn't reached February.
    def self.build(year:, closes:, finished:)
      us_stocks = closes.find { |group| group.key == :us_stocks }
      return unless us_stocks && (finished || us_stocks.last_date.month >= FIRST_MONTH)

      new(year: year, closes: closes, finished: finished, last_date: us_stocks.last_date)
    end

    def initialize(year:, closes:, finished:, last_date:)
      @year = year
      @closes = closes
      @finished = finished
      @last_date = last_date
    end

    def finished? = @finished

    def numbers
      @numbers ||= [with_dividends, records, fall, *days, big_moves, markets, sectors, forecast, claude].compact
    end

    private

    def with_dividends
      returns = Articles::CalendarReturnsService.call(symbol: WITH_DIVIDENDS)
      row = returns&.rows&.find { |found| found.year == year }
      return unless row

      full = returns.full_years
      Number.new(key: :with_dividends, figures: { change: row.change },
                 usual: usual(ChangeSummary.of(full.map(&:change)).average, full.first&.year))
    end

    def records
      index = RecordHighs::IndexPage.build.sp500_index
      count = index&.records_in(year)
      return unless count

      since = [USUAL_SINCE, index.counted_from.year].max
      Number.new(key: :records, figures: { count: count }, usual: usual(index.average_records(since)&.round, since))
    end

    def fall
      index = YearlyFalls::IndexPage.build.sp500_index
      found = index && index.result.years[year]
      return unless found&.from

      Number.new(key: :fall, figures: { change: found.fall, from: found.from, to: found.to },
                 usual: usual(index.median_fall, index.full_years_since))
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
                 usual: usual(index.usual(BIG_MOVE)&.round, index.full_years_since))
    end

    def markets
      rows = Ranking.new(@closes).rows
      pair(:markets, rows.first, rows.last) if rows.many?
    end

    # Only finished years have leaders, and a fund's last close of the year can come after the stocks'.
    def sectors
      leaders = Sectors::IndexPage.build.history.years.find { |found| found.year == year } if finished?
      return pair(:sectors, leaders.best, leaders.worst) if leaders

      rows = @closes.find { |group| group.key == :sectors }&.rows || []
      pair(:sectors, rows.first, rows.last) if rows.many?
    end

    def forecast
      found = WallStreetForecasts::IndexPage.build.years.find { |row| row.year == year }
      Number.new(key: :forecast, figures: { said: found.said, change: found.change }) if found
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

    def usual(value, since) = (Usual.new(value: value, since: since) if value)
  end
end
