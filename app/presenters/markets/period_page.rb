# frozen_string_literal: true

module Markets
  # What the pages of a month, of a quarter and of a year share. Each names its `year` and its `period`.
  class PeriodPage
    HEADLINES = { stocks: "^SP500TR", bonds: "AGG", gold: "GC=F", bitcoin: "BTC-USD" }.freeze

    def months = PeriodService.months.select { |month| month.year == year }
    def quarters = @quarters ||= PeriodService.quarters

    def groups = @groups ||= PeriodService.call(dates: period)

    # The dates most groups share: crypto trades every day, so it can stand a day apart.
    def dates
      @dates ||= groups.map(&:dates).tally.max_by { |_dates, count| count }.first
    end

    # nil unless every headline has a figure, so the sentence is never half empty.
    def headlines
      changes = groups.flat_map(&:rows).to_h { |row| [row.symbol, row.change] }
      figures = HEADLINES.transform_values { |symbol| changes[symbol] }
      figures if figures.values.all?
    end
  end
end
