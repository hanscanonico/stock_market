# frozen_string_literal: true

module AssetImporters
  class BaseImporterService
    include Callable

    def initialize(symbol:, name:, description: nil, category: nil)
      @symbol = symbol
      @name = name
      @description = description || "#{name} (#{symbol})"
      @category = category || Asset.determine_category(symbol)
      @import_stats = { imported: 0, skipped: 0, errors: 0 }
    end

    # Main entry point - standardized to use `call` instead of `import`
    def call
      create_or_find_asset
      process_data
      log_results
      { asset: @asset, import_stats: @import_stats }
    end

    # Alias for backward compatibility
    alias import call

    private

    attr_reader :asset, :import_stats

    def create_or_find_asset
      @asset = Asset.find_or_initialize_by(symbol: @symbol)
      if @asset.new_record?
        model_class = Asset.model_class_for_category(@category)
        assetable = model_class.new
        @asset.assetable = assetable
        @asset.name = @name
        @asset.description = @description
        assign_currency(@asset, assetable, model_class)
        @asset.save!
      end

      Rails.logger.info "Asset record: #{@asset.name} (#{@asset.symbol}) [#{@asset.category}]"
    end

    def assign_currency(asset, assetable, _model_class)
      currency_data = Asset.currency_for_symbol(@symbol)
      if currency_data[:base_currency]
        assetable.base_currency = currency_data[:base_currency]
        assetable.quote_currency = currency_data[:quote_currency]
        asset.currency = currency_data[:quote_currency]
      else
        asset.currency = currency_data[:currency]
      end
    end

    def process_data
      raise NotImplementedError, "#{self.class} must implement #process_data"
    end

    def create_asset_value(attributes)
      date = attributes[:date]

      # Check for existing record
      existing_record = @asset.asset_values.find_by(date: date)
      if existing_record
        @import_stats[:skipped] += 1
        return nil
      end

      # Create new record
      asset_value = @asset.asset_values.create!(attributes)
      @import_stats[:imported] += 1

      # Progress indicator
      if (@import_stats[:imported] % 1000).zero?
        Rails.logger.debug do
          "Imported #{@import_stats[:imported]} records..."
        end
      end

      asset_value
    rescue ActiveRecord::ActiveRecordError => e
      # Per-row failures must not abort the whole import; tally and continue,
      # but report so persistent data issues surface in Sentry.
      @import_stats[:errors] += 1
      Rails.logger.error "Error creating record: #{e.message}"
      Sentry.capture_exception(e, extra: { symbol: @symbol, date: date }) if Sentry.initialized?
      nil
    end

    def log_results
      Rails.logger.info "Import completed!"
      Rails.logger.info "Records imported: #{@import_stats[:imported]}"
      Rails.logger.info "Records skipped (already existed): #{@import_stats[:skipped]}"
      Rails.logger.info "Errors: #{@import_stats[:errors]}"
      Rails.logger.info "Total records in database: #{@asset.asset_values.count}"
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
