# frozen_string_literal: true

module JanuaryEffects
  class IndexPage
    SMALL = "^RUT"
    LARGE = "^GSPC"

    delegate :last_month, :running, :averages, to: :result, allow_nil: true

    def self.build = new

    def any? = result.present?
    def years = result.januaries.reverse
    def first_year = result.januaries.first.first_day.year
    # The page only changes at the end of a month, but for the January under way.
    def last_date = running ? result.last_date : last_month&.end_of_month
    def january = averages.fetch(1)

    def best_month = averages.max_by { |_, average| average.gap }
    def worst_month = averages.min_by { |_, average| average.gap }

    private

    def result
      return @result if defined?(@result)

      @result = Assets::JanuaryEffectService.call(small: SMALL, large: LARGE)
    end
  end
end
