# frozen_string_literal: true

module Sectors
  class IndexPage < GroupReturns::BenchmarkedPage
    include GroupReturns::ComparedNow

    GROUP = "sp-500-sectors"
    SYMBOLS = Markets::PeriodService::GROUPS.fetch(:sectors)

    delegate :any?, to: :history, prefix: true

    def self.name_of(symbol) = I18n.t(symbol, scope: "markets.names")

    def name_lines(row) = { name: self.class.name_of(row.symbol), detail: row.symbol }
    def last_date = session_date
    def market_years = @market_years ||= Markets::PeriodService.years
    def summary = "sectors/summary"

    def history = @history ||= YearLeaders.new(symbols: SYMBOLS, benchmark: BENCHMARK)

    private

    def symbols = SYMBOLS
  end
end
