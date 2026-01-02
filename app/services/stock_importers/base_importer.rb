# frozen_string_literal: true

module StockImporters
  class BaseImporter
    attr_reader :stock, :import_stats

    def initialize(symbol:, name:, description: nil, category: nil)
      @symbol = symbol
      @name = name
      @description = description || "#{name} (#{symbol})"
      @category = category || Stock.determine_category(symbol)
      @import_stats = { imported: 0, skipped: 0, errors: 0 }
    end

    def import
      create_or_find_stock
      process_data
      log_results
    end

    private

    def create_or_find_stock
      @stock = Stock.find_or_create_by(symbol: @symbol) do |s|
        s.name = @name
        s.description = @description
        s.category = @category
      end

      puts "Stock record: #{@stock.name} (#{@stock.symbol}) [#{@stock.category}]"
    end

    def process_data
      raise NotImplementedError, "#{self.class} must implement #process_data"
    end

    def create_stock_value(attributes)
      date = attributes[:date]

      # Check for existing record
      existing_record = @stock.stock_values.find_by(date: date)
      if existing_record
        @import_stats[:skipped] += 1
        return nil
      end

      # Create new record
      stock_value = @stock.stock_values.create!(attributes)
      @import_stats[:imported] += 1

      # Progress indicator
      puts "Imported #{@import_stats[:imported]} records..." if (@import_stats[:imported] % 1000).zero?

      stock_value
    rescue StandardError => e
      @import_stats[:errors] += 1
      puts "Error creating record: #{e.message}"
      nil
    end

    def log_results
      puts "Import completed!"
      puts "Records imported: #{@import_stats[:imported]}"
      puts "Records skipped (already existed): #{@import_stats[:skipped]}"
      puts "Errors: #{@import_stats[:errors]}"
      puts "Total records in database: #{@stock.stock_values.count}"
    end

    def parse_date(date_string)
      return nil unless date_string

      formats = [
        "%Y-%m-%d",
        "%Y-%m-%d %H:%M:%S",
        "%Y-%m-%d %H:%M:%S%z",
        "%Y-%m-%d %H:%M:%S%:z",
        "%m/%d/%Y",
        "%d/%m/%Y",
        "%Y-%m-%dT%H:%M:%S",
        "%Y-%m-%dT%H:%M:%S%z",
        "%Y-%m-%dT%H:%M:%S%:z"
      ]

      formats.each do |format|
        return Date.strptime(date_string.strip, format)
      rescue ArgumentError
        next
      end

      begin
        Date.parse(date_string.strip)
      rescue ArgumentError
        puts "Warning: Could not parse date: #{date_string}"
        nil
      end
    end
  end
end
