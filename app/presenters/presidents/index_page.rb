# frozen_string_literal: true

module Presidents
  class IndexPage
    include BothIndexes

    STUDY = "presidents"
    LEADERS = { sp500: Presidencies::UNITED_STATES, cac40: Presidencies::FRANCE }.freeze
    # Below this many presidents who stayed as long, the comparison says nothing.
    MIN_COMPARED = 3
    MIN_DAYS = 30
    COLUMNS = %i[change yearly fall].freeze

    Index = Data.define(:scope, :key, :name, :symbol, :result) do
      delegate :last_date, :unfinished, :days, to: :result

      def terms = result.terms.reverse
      def completed = result.terms - [unfinished]

      # Prices can stop before a term ends: only today's date says who is in office.
      def current = (unfinished if unfinished && Date.current < unfinished.to)

      def so_far(live)
        return unless current

        LiveQuotes::PeriodSoFar.new(change: current.change, as_of: last_date, last_day: current.to - 1, live: live)
      end

      def rises = completed.count { |term| term.change.positive? }
      def worst_and_best = completed.select(&:yearly).minmax_by(&:yearly)
      def compared = current && days >= MIN_DAYS ? completed.filter_map(&:same_day) : []
      def compared? = compared.size >= MIN_COMPARED
      def columns = compared? ? [*COLUMNS, :same_day] : COLUMNS

      # A president in office for less than a year has no change per year yet.
      def paced = result.terms.select(&:yearly)
      def chart = (Charts::Columns.new(paced.to_h { [it.from, it.yearly] }) if paced.many?)
      def ahead = compared.count { |change| change > current.change }
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    def last_date = indexes.map(&:last_date).max

    private

    def cac40 = index(:cac40, "CAC 40", "^FCHI")
    def sp500 = index(:sp500, "S&P 500", "^GSPC")

    def index(key, name, symbol)
      result = Assets::PresidenciesService.call(symbol: symbol, presidencies: self.class::LEADERS.fetch(key))
      Index.new(scope: self.class::STUDY, key: key, name: name, symbol: symbol, result: result)
    end
  end
end
