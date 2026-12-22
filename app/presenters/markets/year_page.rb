# frozen_string_literal: true

module Markets
  class YearPage
    HEADLINES = { stocks: "^SP500TR", bonds: "AGG", gold: "GC=F", bitcoin: "BTC-USD" }.freeze

    attr_reader :year, :groups

    def self.build(year:)
      new(year: year)
    end

    def self.latest_year
      YearService.years.last or raise ActiveRecord::RecordNotFound
    end

    def initialize(year:)
      @year = year
      raise ActiveRecord::RecordNotFound unless years.include?(year)

      @groups = YearService.call(year: year)
      raise ActiveRecord::RecordNotFound if groups.empty?
    end

    def finished? = YearService.finished?(year)

    def title_key = finished? ? "markets.title" : "markets.title_so_far"

    def other_years = years.reverse - [year]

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

    private

    def years = @years ||= YearService.years
  end
end
