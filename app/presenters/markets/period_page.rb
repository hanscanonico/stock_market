# frozen_string_literal: true

module Markets
  # What the pages of a month, of a quarter and of a year share. Each names its `year` and its `period`.
  class PeriodPage
    HEADLINES = { stocks: "^SP500TR", bonds: "AGG", gold: "GC=F", bitcoin: "BTC-USD" }.freeze

    # The page of "2026", of "2026" and "12", or of "2026" and "q4".
    def self.at(year, part = nil)
      return YearPage.build(year: year.to_i) unless part
      return MonthPage.build(month: Date.new(year.to_i, part.to_i)) unless part.start_with?("q")

      QuarterPage.build(quarter: Date.new(year.to_i, (part.delete_prefix("q").to_i * 3) - 2))
    end

    # What `at` takes after the year: nothing for the year itself.
    def part = nil

    def months = PeriodService.months.select { |month| month.year == year }
    def quarters = @quarters ||= PeriodService.quarters
    def finished? = PeriodService.finished?(period)

    def groups = now ? now.groups : closes

    # Decimals of a change: over one day, most are too small for one.
    def precision = 1

    # The current prices, for a period under way.
    def now
      return @now if defined?(@now)

      @now = (PricesNow.new(groups: closes, period: period) unless finished?)
    end

    def prices_of(group) = now ? group.rows.map { |row| now.listed(row) } : []

    # The dates most groups share: crypto trades every day, so it can stand a day apart.
    def dates
      @dates ||= closes.map(&:dates).tally.max_by { |_dates, count| count }.first
    end

    # nil unless every headline has a figure, so the sentence is never half empty.
    def headlines
      changes = groups.flat_map(&:rows).to_h { |row| [row.symbol, row.change] }
      figures = HEADLINES.transform_values { |symbol| changes[symbol] }
      figures if figures.values.all?
    end

    # nil with a single market, which has nothing to stand beside.
    def ranking
      ranked = Ranking.new(groups)
      ranked if ranked.rows.many?
    end

    # The year in numbers, which a month and a quarter don't have.
    def numbers = nil

    # What a refresh can replace.
    def known_numbers = (numbers if numbers && now.known?(YearNumbers::LIVE_SYMBOLS))
    def known_groups = groups.select { |group| now.known?(group.rows.map(&:symbol)) }
    def known_headlines = (headlines if now.known?(HEADLINES.values))
    def known_ranking = (ranking if now.known?(Ranking::SYMBOLS))

    private

    def closes = @closes ||= PeriodService.call(dates: period)
  end
end
