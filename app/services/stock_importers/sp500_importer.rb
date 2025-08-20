# frozen_string_literal: true

module StockImporters
  class Sp500Importer < CsvImporter
    def initialize(file_path: nil)
      file_path ||= Rails.root.join("sp500_data.csv")

      super(
        file_path: file_path,
        symbol: "^GSPC",
        name: "S&P 500",
        index: "S&P 500",
        description: "S&P 500 Index - Market capitalization-weighted index of 500 large-cap stocks"
      )
    end
  end
end
