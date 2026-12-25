# frozen_string_literal: true

module Sitemaps
  module Rankings
    def self.last_dates
      {
        "/cac-40-stocks" => Cac40Stocks::IndexPage.build.session_date,
        "/largest-etfs" => LargestEtfs::IndexPage.build.session_date,
        "/most-volatile-stocks" => Volatilities::IndexPage.build.last_date,
        "/stocks-up-every-year" => YearlyRuns::IndexPage.build.last_date,
        "/biggest-stock-moves" => StockMoves::YearPage.running.session_date
      }
    end
  end
end
