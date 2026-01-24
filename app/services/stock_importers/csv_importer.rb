# frozen_string_literal: true

require "csv"

module StockImporters
  class CsvImporter < BaseImporter
    attr_reader :file_path, :column_mapping

    def initialize(file_path:, symbol:, name:, description: nil, category: nil, column_mapping: nil)
      super(symbol: symbol, name: name, description: description, category: category)
      @file_path = file_path
      @column_mapping = column_mapping || default_column_mapping
    end

    def call
      validate_file_exists
      validate_headers
      super
    end

    # Alias for backward compatibility
    alias import call

    private

    def process_data
      Rails.logger.info "Starting CSV import from: #{@file_path}"
      Rails.logger.info "Detected headers: #{headers.join(', ')}"

      CSV.foreach(@file_path, headers: true) do |row|
        attributes = build_attributes_from_row(row)
        next unless attributes[:date]

        create_stock_value(attributes)
      end
    end

    def validate_file_exists
      return if File.exist?(@file_path)

      raise ArgumentError, "File not found: #{@file_path}"
    end

    def validate_headers
      required_columns = %w[date open high low close]
      missing_columns = []

      required_columns.each do |col|
        missing_columns << col unless headers.any? { |h| @column_mapping[h] == col }
      end

      return unless missing_columns.any?

      raise ArgumentError, "Missing required columns: #{missing_columns.join(', ')}"
    end

    def headers
      @headers ||= begin
        first_line = File.readlines(@file_path).first.strip
        CSV.parse_line(first_line)
      end
    end

    def build_attributes_from_row(row)
      # Default values for optional fields
      attributes = {
        dividends: 0.0,
        stock_splits: 0.0
      }

      @headers.each do |header|
        db_field = @column_mapping[header]
        next unless db_field

        value = row[header]
        next if value.nil? || value.strip.empty?

        case db_field
        when "date"
          attributes[:date] = parse_date(value)
        when "open", "high", "low", "close", "dividends", "stock_splits"
          attributes[db_field.to_sym] = value.to_f
        when "volume"
          attributes[db_field.to_sym] = value.to_i
        end
      end

      attributes
    end

    def default_column_mapping
      {
        "date" => "date",
        "Date" => "date",
        "DATE" => "date",
        "open" => "open",
        "Open" => "open",
        "OPEN" => "open",
        "high" => "high",
        "High" => "high",
        "HIGH" => "high",
        "low" => "low",
        "Low" => "low",
        "LOW" => "low",
        "close" => "close",
        "Close" => "close",
        "CLOSE" => "close",
        "volume" => "volume",
        "Volume" => "volume",
        "VOLUME" => "volume",
        "dividends" => "dividends",
        "Dividends" => "dividends",
        "DIVIDENDS" => "dividends",
        "stock_splits" => "stock_splits",
        "Stock Splits" => "stock_splits",
        "STOCK_SPLITS" => "stock_splits"
      }
    end
  end
end
