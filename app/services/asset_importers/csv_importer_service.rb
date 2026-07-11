# frozen_string_literal: true

require "csv"

module AssetImporters
  class CsvImporterService < BaseImporterService
    PRICE_FIELDS = %i[open high low close].freeze
    NUMERIC_FIELDS = %i[open high low close volume dividends stock_splits].freeze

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
      @asset.refresh_price_cache!
      Asset.reset_counters(@asset.id, :asset_values)
    end

    def build_rows
      rows = []
      seen_dates = Set.new

      CSV.foreach(@file_path, headers: true) do |row|
        attributes = build_attributes_from_row(row)
        next if placeholder_row?(attributes)

        if (error = row_error(attributes))
          @import_stats[:errors] += 1
          Rails.logger.warn "Rejected CSV row (#{error}): #{row.to_h}"
          next
        end

        if seen_dates.add?(attributes[:date])
          rows << attributes.merge(asset_id: @asset.id)
        else
          @import_stats[:skipped] += 1
        end
      end

      rows
    end

    # Providers pad exports with price-less rows (holidays, halted sessions);
    # they carry no data worth reporting as an error.
    def placeholder_row?(attributes)
      PRICE_FIELDS.all? { |field| attributes[field].nil? }
    end

    # Mirrors the Assets::Value validations that insert_all! bypasses.
    def row_error(attributes)
      return "invalid or missing date" unless attributes[:date].is_a?(Date)
      return "date in the future" if attributes[:date] > Date.current

      values = attributes.values_at(*NUMERIC_FIELDS)
      return "missing or non-numeric value" if values.any?(&:nil?)
      return "negative value" if values.any?(&:negative?)
      return "high below low" if attributes[:high] < attributes[:low]

      nil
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
      @import_stats[:skipped] += existing_dates.size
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
          # Float() (not to_f) so provider garbage like "N/A" surfaces as a
          # rejected row instead of silently becoming a 0.0 price.
          attributes[db_field.to_sym] = Float(value, exception: false)
        when "volume"
          attributes[db_field.to_sym] = Float(value, exception: false)&.round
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
