# frozen_string_literal: true

module Sectors
  class IndexPage < GroupReturns::BenchmarkedPage
    include GroupReturns::CurrentPrices

    GROUP = "sp-500-sectors"
    SYMBOLS = Markets::PeriodService::GROUPS.fetch(:sectors)

    delegate :any?, to: :history, prefix: true

    def self.name_of(symbol) = I18n.t(symbol, scope: "markets.names")

    def label(row) = "#{self.class.name_of(row.symbol)} (#{row.symbol})"
    def last_date = session_date
    def market_years = @market_years ||= Markets::PeriodService.years
    def summary = "sectors/summary"

    # Funds at today's prices can't be compared with an index at yesterday's: the sentence then stays on the closes.
    def compared_at_close? = now.present? && !now.same_day?
    def summary_known? = super && now.same_day?

    def history = @history ||= YearLeaders.new(symbols: SYMBOLS, benchmark: BENCHMARK)

    private

    def symbols = SYMBOLS
    def compared_rows = compared_at_close? ? result.rows : super
  end
end
