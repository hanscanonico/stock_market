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

    # Standardized API - .call class method
    def self.call(...)
      new(...).call
    end

    # Main entry point - standardized to use `call` instead of `import`
    def call
      create_or_find_stock
      process_data
      log_results
    end

    # Alias for backward compatibility
    alias import call

    private

    def create_or_find_stock
      @stock = Stock.find_or_create_by(symbol: @symbol) do |s|
        s.name = @name
        s.description = @description
        s.category = @category
      end

      Rails.logger.info "Stock record: #{@stock.name} (#{@stock.symbol}) [#{@stock.category}]"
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
      if (@import_stats[:imported] % 1000).zero?
        Rails.logger.debug do
          "Imported #{@import_stats[:imported]} records..."
        end
      end

      stock_value
    rescue StandardError => e
      @import_stats[:errors] += 1
      Rails.logger.error "Error creating record: #{e.message}"
      nil
    end

    def log_results
      Rails.logger.info "Import completed!"
      Rails.logger.info "Records imported: #{@import_stats[:imported]}"
      Rails.logger.info "Records skipped (already existed): #{@import_stats[:skipped]}"
      Rails.logger.info "Errors: #{@import_stats[:errors]}"
      Rails.logger.info "Total records in database: #{@stock.stock_values.count}"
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
        Rails.logger.warn "Warning: Could not parse date: #{date_string}"
        nil
      end
    end
  end
end
