# frozen_string_literal: true

module StockImporters
  class StockImporter < CsvImporter
    def initialize(file_path:, symbol:, name:, description: nil, category: nil)
      # Auto-generate description if not provided
      description ||= "#{name} (#{symbol})"

      super
    end
  end
end
