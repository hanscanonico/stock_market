# frozen_string_literal: true

module Assets
  class SyncService
    include Callable

    RECENT_PRICE_DAYS = 7
    RECENT_REREAD_DAYS = 30
    PRICE_FIELDS = %i[open high low close].freeze
    PRICE_TOLERANCE = BigDecimal("0.0001")
    NUMERIC_FIELDS = (PRICE_FIELDS + %i[volume dividends stock_splits]).freeze
    HISTORIES = %i[reread full merge].freeze

    class_attribute :price_source, instance_accessor: false, default: PriceSources::YahooService.new

    # history: :reread follows the source's revisions, :full replaces the stored history, :merge only adds
    # and overwrites rows (a file isn't a full history, and ignores since).
    def initialize(symbol:, name:, category:, description: nil, history: :reread,
                   price_source: self.class.price_source)
      raise ArgumentError, "unknown history #{history.inspect}" unless HISTORIES.include?(history)

      @symbol = symbol
      @name = name
      @category = category
      @description = description
      @history = history
      @price_source = price_source
    end

    # A rescue rather than a transaction: a fetch can take minutes, too long to hold a connection.
    def call
      asset = resolve_asset
      rows = write_bars(asset)
      adopt_source_currency(asset, rows.last[:currency])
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
      asset.description = @description if @description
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

    def write_bars(asset)
      return store(asset, usable_rows(fetch(since: nil))) if @history == :merge

      rows = reread_rows(asset) if @history == :reread
      return store(asset, rows) if rows

      replace_history(asset, usable_rows(fetch(since: nil)))
    end

    # The source quotes the bars, so its currency wins over the configured tag.
    def adopt_source_currency(asset, currency)
      return if currency.blank? || currency == asset.currency

      Rails.logger.warn "#{@symbol}: currency #{asset.currency.inspect} replaced by #{currency} from the price source"
      asset.update!(currency: currency)
    end

    # Nil when the asset needs its full history: it has none yet, or the source has revised the bars it has.
    def reread_rows(asset)
      latest = asset.asset_values.maximum(:date)
      return unless latest

      rows = usable_rows(fetch(since: latest - RECENT_REREAD_DAYS))
      require_newer_bar(rows, latest) if latest <= Date.current - RECENT_PRICE_DAYS
      rows unless revised?(asset, rows, latest)
    end

    def fetch(since:)
      @price_source.fetch(symbol: @symbol, since: since)
    end

    # Old bars alone must not stamp a dead symbol as synced: it stays stale (ADR 0001).
    def require_newer_bar(rows, latest)
      return if rows.any? { |row| row[:date] > latest }

      raise PriceSources::NoDataError, "#{@symbol}: no bar after #{latest}"
    end

    # A split or dividend rescales every earlier bar. The newest stored bar is left out: its session may
    # have been revised since without any adjustment.
    def revised?(asset, rows, latest)
      stored_closes = asset.asset_values.where(date: ...latest).where(date: rows.pluck(:date)).pluck(:date, :close).to_h
      rows.any? { |row| stored_closes.key?(row[:date]) && !same_price?(stored_closes[row[:date]], row[:close]) }
    end

    # Within one unit of the fourth decimal, or a ten-thousandth of a price under one unit: rounding is no revision.
    def same_price?(stored, fetched)
      (stored - fetched).abs <= PRICE_TOLERANCE * [stored, 1].min
    end

    # An empty result proves nothing (ADR 0001), but rows that all turn out unusable are the source's answer.
    def usable_rows(rows)
      raise PriceSources::FetchError, "#{@symbol}: the price source returned no rows" if rows.empty?

      own = rows.reject { |row| SymbolsNames::MisfiledBars.include?(@symbol, row[:date]) }
      priced = own.reject { |row| PRICE_FIELDS.all? { |field| row[field].nil? } }
      valid = BarRescale.apply(@symbol, priced).filter_map { |row| usable_row(row) }
      raise PriceSources::NoDataError, "#{@symbol}: no usable rows among #{rows.size}" if valid.empty?

      valid.uniq { |row| row[:date] }
    end

    # Mirrors the Assets::Value validations that upsert_all bypasses.
    def usable_row(row)
      row = within_range(fill_zero_prices(as_stored(row))) if row.values_at(*NUMERIC_FIELDS).all?(Numeric)
      error = row_error(row)
      Rails.logger.warn "Rejected #{@symbol} price row (#{error}): #{row}" if error
      row unless error
    end

    # The checks must see the prices as they will be stored.
    def as_stored(row)
      row.merge(PRICE_FIELDS.index_with { |field| Assets::Value.type_for_attribute(field).cast(row[field]) })
    end

    # Yahoo sometimes sends an index bar with only its close; a flat bar keeps range-based indicators sane.
    def fill_zero_prices(row)
      zeros = PRICE_FIELDS.select { |field| row[field].zero? }
      return row if zeros.empty? || zeros.include?(:close)

      Rails.logger.warn "Filled #{@symbol} zero #{zeros.join('/')} from the close: #{row}"
      filled = row.merge(zeros.index_with { row[:close] })
      prices = filled.values_at(*PRICE_FIELDS)
      filled.merge(high: prices.max, low: prices.min)
    end

    # Yahoo's close can sit outside its own high and low: a thin future settles away from its last trade.
    def within_range(row)
      return row if row[:high] < row[:low]

      prices = row.values_at(*PRICE_FIELDS)
      row.merge(high: prices.max, low: prices.min)
    end

    def row_error(row)
      date_error(row[:date]) || value_error(row)
    end

    def date_error(date)
      return "invalid or missing date" unless date.is_a?(Date)

      "date in the future" if date > Date.current
    end

    def value_error(row)
      values = row.values_at(*NUMERIC_FIELDS)
      return "missing or non-numeric value" if values.any?(&:nil?)
      return "negative value" if values.any?(&:negative?)
      return "zero close" if row[:close].zero?

      "high below low" if row[:high] < row[:low]
    end

    def store(asset, rows)
      upsert(asset, rows)
      refresh_caches(asset)
      rows
    end

    # Bars older than the source's first one stay: a CSV backfill, or a renamed instrument's earlier history.
    def replace_history(asset, rows)
      dates = rows.pluck(:date)
      Assets::Value.transaction do
        dropped = asset.asset_values.where(date: dates.min..dates.max).pluck(:date) - dates
        asset.asset_values.where(date: dropped).delete_all if dropped.any?
        upsert(asset, rows)
      end
      refresh_caches(asset)
      rows
    end

    def upsert(asset, rows)
      Assets::Value.upsert_all(rows.map { |row| row.slice(:date, *NUMERIC_FIELDS).merge(asset_id: asset.id) },
                               unique_by: %i[asset_id date], record_timestamps: true)
    end

    # upsert_all and delete_all bypass callbacks and counter_cache.
    def refresh_caches(asset)
      asset.refresh_price_cache!
      Asset.reset_counters(asset.id, :asset_values)
    end
  end
end
