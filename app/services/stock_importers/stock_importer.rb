# frozen_string_literal: true

module StockImporters
  class StockImporter < CsvImporter
    def initialize(file_path:, symbol:, name:, index: nil, description: nil)
      # Auto-generate description if not provided
      description ||= "#{name} (#{symbol}) - #{index || 'Stock'}"

      super
    end
  end
end
