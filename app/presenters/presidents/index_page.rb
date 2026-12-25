# frozen_string_literal: true

module Presidents
  class IndexPage
    STUDY = "presidents"
    # Below this many presidents who stayed as long, the comparison says nothing.
    MIN_COMPARED = 3
    MIN_DAYS = 30
    COLUMNS = %i[change yearly fall].freeze

    Index = Data.define(:key, :name, :symbol, :result) do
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
      def ahead = compared.count { |change| change > current.change }
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the index of their own market first.
    def indexes
      @indexes ||= (@locale == :fr ? [cac40, sp500] : [sp500, cac40]).select(&:result)
    end

    def last_date = indexes.map(&:last_date).max

    private

    def cac40 = index(:cac40, "CAC 40", "^FCHI", Presidencies::FRANCE)
    def sp500 = index(:sp500, "S&P 500", "^GSPC", Presidencies::UNITED_STATES)

    def index(key, name, symbol, presidencies)
      result = Assets::PresidenciesService.call(symbol: symbol, presidencies: presidencies)
      Index.new(key: key, name: name, symbol: symbol, result: result)
    end
  end
end
