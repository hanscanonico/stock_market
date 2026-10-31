# frozen_string_literal: true

module Assets
  class SyncService
    include Callable

    RECENT_PRICE_DAYS = 7
    RECENT_REREAD_DAYS = 30
    PRICE_FIELDS = %i[open high low close].freeze
    NUMERIC_FIELDS = (PRICE_FIELDS + %i[volume dividends stock_splits]).freeze

    class_attribute :price_source, instance_accessor: false, default: PriceSources::YahooService.new

    def initialize(symbol:, name:, category:, description: nil, price_source: self.class.price_source)
      @symbol = symbol
      @name = name
      @category = category
      @description = description
      @price_source = price_source
    end

    # A rescue rather than a transaction: a fetch can take minutes, too long to hold a connection.
    def call
      asset = resolve_asset
      rows = @price_source.fetch(symbol: @symbol, since: fetch_since(asset))
      store(asset, usable_rows(rows))
      asset.update_column(:last_synced_at, Time.current)
      asset.reload
    rescue StandardError
      asset.destroy if @newly_created && asset
      raise
    end

    private

    def resolve_asset
      asset = Asset.find_or_initialize_by(symbol: @symbol)
      @newly_created = asset.new_record?
      asset.name = @name
      asset.description = @description if asset.description.blank?
      build_assetable(asset) if @newly_created
      asset.save!
      asset
    end

    def build_assetable(asset)
      asset.assetable = Asset.model_class_for_category(@category).new
      currency = Asset.currency_for_symbol(@symbol)
      pair = currency[:base_currency].present?
      asset.assetable.assign_attributes(currency.slice(:base_currency, :quote_currency)) if pair
      asset.currency = pair ? currency[:quote_currency] : currency[:currency]
    end

    def fetch_since(asset)
      latest = asset.asset_values.maximum(:date)
      return unless latest

      latest > Date.current - RECENT_PRICE_DAYS ? Date.current - RECENT_REREAD_DAYS : latest + 1
    end

    # An empty result proves nothing (ADR 0001), but rows that all turn out unusable are the source's answer.
    def usable_rows(rows)
      raise PriceSources::FetchError, "#{@symbol}: the price source returned no rows" if rows.empty?

      priced = rows.reject { |row| PRICE_FIELDS.all? { |field| row[field].nil? } }
      valid = priced.select { |row| valid_row?(row) }
      raise PriceSources::NoDataError, "#{@symbol}: no usable rows among #{rows.size}" if valid.empty?

      valid.uniq { |row| row[:date] }
    end

    # Mirrors the Assets::Value validations that insert_all! bypasses.
    def valid_row?(row)
      error = row_error(row)
      Rails.logger.warn "Rejected #{@symbol} price row (#{error}): #{row}" if error
      error.nil?
    end

    def row_error(row)
      return "invalid or missing date" unless row[:date].is_a?(Date)
      return "date in the future" if row[:date] > Date.current

      values = row.values_at(*NUMERIC_FIELDS)
      return "missing or non-numeric value" if values.any?(&:nil?)
      return "negative value" if values.any?(&:negative?)

      "high below low" if row[:high] < row[:low]
    end

    def store(asset, rows)
      stored_dates = asset.asset_values.where(date: rows.pluck(:date)).pluck(:date).to_set
      new_rows = rows.reject { |row| stored_dates.include?(row[:date]) }.map { |row| row.merge(asset_id: asset.id) }
      Assets::Value.insert_all!(new_rows, record_timestamps: true) if new_rows.any?

      # insert_all! bypasses callbacks and counter_cache.
      asset.refresh_price_cache!
      Asset.reset_counters(asset.id, :asset_values)
    end
  end
end
