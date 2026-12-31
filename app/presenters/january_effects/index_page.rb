# frozen_string_literal: true

module JanuaryEffects
  class IndexPage
    STUDY = "january_effects"
    SMALL = "^RUT"
    LARGE = "^GSPC"
    NAMES = { SMALL => "Russell 2000", LARGE => "S&P 500" }.freeze

    Index = Data.define(:name, :symbol, :month) do
      def so_far(live) = LiveQuotes::PeriodSoFar.january_of(month, live)
    end

    delegate :last_month, :averages, to: :result, allow_nil: true

    def self.build = new

    def any? = result.present?
    def years = result.januaries.reverse
    def first_year = result.januaries.first.first_day.year
    # The page only changes at the end of a month, but for the January under way.
    def last_date = result && (result.last_date.month == 1 ? result.last_date : last_month.end_of_month)

    # From the first day of January to the first close of February.
    def indexes
      return [] unless result && (result.last_date.month == 1 || Date.current.month == 1)

      NAMES.map { |symbol, name| Index.new(name: name, symbol: symbol, month: result.under_way.fetch(symbol)) }
    end

    def january = averages.fetch(1)
    def months_chart = Charts::Columns.new(averages.transform_values { [it.gap] })
    def years_chart = (Charts::Columns.new(result.januaries.to_h { [it.first_day.year, [it.gap]] }) if years.many?)

    def best_month = averages.max_by { |_, average| average.gap }
    def worst_month = averages.min_by { |_, average| average.gap }

    private

    def result
      return @result if defined?(@result)

      @result = Assets::JanuaryEffectService.call(small: SMALL, large: LARGE)
    end
  end
end
