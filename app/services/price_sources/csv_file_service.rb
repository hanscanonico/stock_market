# frozen_string_literal: true

require "csv"

module PriceSources
  # Parsing only: a value it can't read comes back nil, and Assets::SyncService decides what to reject.
  class CsvFileService
    REQUIRED_FIELDS = %i[date open high low close].freeze
    FIELDS = (REQUIRED_FIELDS + %i[volume dividends stock_splits currency]).freeze
    DATE_FORMATS = [
      "%Y-%m-%d",
      "%Y-%m-%d %H:%M:%S",
      "%Y-%m-%d %H:%M:%S%z",
      "%Y-%m-%d %H:%M:%S%:z",
      "%m/%d/%Y",
      "%d/%m/%Y",
      "%Y-%m-%dT%H:%M:%S",
      "%Y-%m-%dT%H:%M:%S%z",
      "%Y-%m-%dT%H:%M:%S%:z"
    ].freeze

    def initialize(path)
      @path = path
    end

    def name_for(_symbol)
      "csv"
    end

    # Ignores the port's symbol: and since:, as a file may backfill older dates. A bad file raises ArgumentError:
    # an operator passed it, so neither of the port's errors fits.
    def fetch(**)
      raise ArgumentError, "File not found: #{@path}" unless File.exist?(@path)

      columns = columns_by_header
      missing = REQUIRED_FIELDS - columns.values
      raise ArgumentError, "Missing required columns: #{missing.join(', ')}" if missing.any?

      CSV.foreach(@path, headers: true).map { |row| parse_row(row, columns) }
    end

    private

    def columns_by_header
      headers = CSV.parse_line(File.foreach(@path).first.to_s) || []
      headers.index_with { |header| header.to_s.strip.downcase.tr(" ", "_").to_sym }
             .select { |_header, field| FIELDS.include?(field) }
    end

    def parse_row(row, columns)
      columns.each_with_object({ dividends: 0.0, stock_splits: 0.0 }) do |(header, field), parsed|
        value = row[header]&.strip
        parsed[field] = parse_value(field, value) if value.present?
      end
    end

    # Float() (not to_f) so garbage like "N/A" is rejected rather than stored as a 0.0 price.
    def parse_value(field, value)
      case field
      when :date then parse_date(value)
      when :currency then value
      when :volume then Float(value, exception: false)&.round
      else Float(value, exception: false)
      end
    end

    def parse_date(value)
      DATE_FORMATS.each do |format|
        return Date.strptime(value, format)
      rescue ArgumentError
        next
      end
      Date.parse(value)
    rescue ArgumentError
      nil
    end
  end
end
