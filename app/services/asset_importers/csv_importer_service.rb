# frozen_string_literal: true

require "csv"

module AssetImporters
  class CsvImporterService < BaseImporterService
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

    attr_reader :file_path, :column_mapping

    def process_data
      Rails.logger.info "Starting CSV import from: #{@file_path}"
      Rails.logger.info "Detected headers: #{headers.join(', ')}"

      rows = build_rows
      return if rows.empty?

      bulk_insert(rows)

      # insert_all! bypasses callbacks and counter_cache — update both once
      Assets::CacheUpdaterService.call(@asset)
      @asset.class.reset_counters(@asset.id, :asset_values)
    end

    def build_rows
      rows = []
      CSV.foreach(@file_path, headers: true) do |row|
        attributes = build_attributes_from_row(row)
        next unless attributes[:date]
        next if %i[open high low close].all? { |k| attributes[k].nil? }

        rows << attributes.merge(asset_type: @asset.class.name, asset_id: @asset.id)
      end
      rows
    end

    def bulk_insert(rows)
      # Pre-filter dates already in the DB so insert_all! needs no conflict handling.
      # Avoids relying on schema cache for ON CONFLICT (schema.rb is intentionally incomplete).
      existing_dates = @asset.asset_values.where(date: rows.pluck(:date)).pluck(:date).to_set
      new_rows = rows.reject { |r| existing_dates.include?(r[:date]) }

      if new_rows.any?
        # rubocop:disable Rails/SkipsModelValidations
        Assets::Value.insert_all!(new_rows, record_timestamps: true)
        # rubocop:enable Rails/SkipsModelValidations
      end

      @import_stats[:imported] = new_rows.size
      @import_stats[:skipped] = existing_dates.size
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
