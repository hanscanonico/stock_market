# frozen_string_literal: true

module RecordHighs
  class IndexPage
    include BothIndexes

    STUDY = "record_highs"
    YEARS_SHOWN = 10

    Index = Data.define(:name, :symbol, :result) do
      delegate :counted_from, :last_date, :record_on, :record_close, :total, :longest_wait, :horizons, to: :result

      # A session that ended above the record sets a new one before its close is stored.
      def latest_record(live)
        record = Assets::RecordCloseService::Record.new(date: record_on, close: record_close)
        return record if live.moving? || !live.ahead_of_closes? || live.price.to_f.round(2) <= record_close.round(2)

        record.with(date: live.date, close: live.price.to_f)
      end

      def share = total * 100.0 / result.sessions
      def five_years_known? = horizons.fetch(60).after_record.total.positive?

      def chart = Charts::Counts.new((counted_from.year..last_date.year).index_with { |year| [records_in(year)] })

      # The latest year that had the most.
      def most_records = chart.values.max_by(&:reverse).flatten

      # Nil for a year its prices never reached.
      def records_in(year) = (result.by_year.fetch(year, 0) if year <= last_date.year)

      # Over the years since +since+ that are over.
      def average_records(since)
        years = since...last_date.year
        years.sum { |year| records_in(year) }.fdiv(years.count) if years.any?
      end
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    def last_date = indexes.map(&:last_date).max
    def years = last_date.year.downto(last_date.year - YEARS_SHOWN + 1)

    private

    def cac40 = index("CAC 40", "^FCHI")
    def sp500 = index("S&P 500", "^GSPC")

    def index(name, symbol)
      Index.new(name: name, symbol: symbol, result: Assets::RecordHighsService.call(symbol: symbol))
    end
  end
end
