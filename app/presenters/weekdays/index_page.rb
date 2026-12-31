# frozen_string_literal: true

module Weekdays
  class IndexPage
    include BothIndexes

    Index = Data.define(:name, :symbol, :result) do
      delegate :first_date, :last_date, :windows, :usual_move, to: :result

      def history = windows.first
      def latest = windows.last

      def chart
        weekdays = Assets::WeekdaysService::WEEKDAYS
        Charts::Columns.new(weekdays.index_with { |weekday| [history.average(weekday), latest.average(weekday)] })
      end

      def summaries(weekday) = windows.map { |window| window.weekdays.fetch(weekday) }
      def all_days = windows.map(&:all_days)
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    def last_date = indexes.map(&:last_date).max
    def famous_patterns = FamousPatterns::IndexPage.outcomes_of(:mondays, :fridays)

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC", from: Extremes::IndexPage::SP500_FROM)

    def index(name, symbol, from: nil)
      Index.new(name: name, symbol: symbol, result: Assets::WeekdaysService.call(symbol: symbol, from: from))
    end
  end
end
