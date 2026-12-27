# frozen_string_literal: true

module Assets
  class ChartWindow
    include CachedRead

    PARAMS = %i[start_date end_date compare_with display_currency comparison_mode].freeze
    DailyClose = Data.define(:date, :close)
    private_constant :DailyClose

    attr_reader :asset, :start_date, :end_date, :compare_with_symbol, :comparison_asset

    def self.resolve(params:)
      new(params: params)
    end

    def initialize(params:)
      @params = params
      @asset = Asset.find_by_symbol!(CGI.unescape(params[:symbol].to_s))
      @start_date = parse_date(params[:start_date])
      @end_date = parse_date(params[:end_date])
      @stored = asset.asset_values.by_date_range(start_date, end_date)
      resolve_comparison
    end

    def starting(date) = self.class.new(params: @params.to_h.merge(start_date: date.iso8601))

    # Their form sends its dates even blank.
    def settings_sent? = @params.key?(:start_date)

    # Not before it is needed: the currencies on offer depend on every date of the window.
    def display_currency
      return @display_currency if defined?(@display_currency)

      @display_currency = resolve_display_currency
    end

    def asset_values = @asset_values ||= @stored.bars

    def comparison_asset_values = @comparison_asset_values ||= stored_comparison&.bars
    def compared? = comparison_asset_values.present?

    # Counted by the database: a long history has over 20,000 bars, and the page shows two of them.
    def bar_count = bar_counts.first
    def traded_bar_count = bar_counts.last

    def first_and_last_bars
      @first_and_last_bars ||= begin
        read_anyway = comparison_asset || target_currency(asset) != asset.currency
        bars = read_anyway ? converted_asset_values : @stored
        [bars.first, bars.last].compact.uniq
      end
    end

    def available_currencies
      @available_currencies ||= begin
        assets = [asset, comparison_asset].compact
        cache_read("currency/list", shared_fingerprint(assets), assets.pluck(:id, :currency), start_date, end_date) do
          Currencies::AvailableTargetsService.with_coverage(sources: currency_sources)
        end
      end
    end

    def chart_params
      @params.to_h.symbolize_keys.slice(*PARAMS).compact_blank
    end

    def converted_asset_values
      @converted_asset_values ||= converted_window(asset, asset_values)
    end

    def converted_comparison_values
      return unless compared?

      @converted_comparison_values ||= converted_window(comparison_asset, comparison_asset_values)
    end

    def chart_data
      @chart_data ||= Charts::DataBuilderService.call(asset: asset, **charted_values)
    end

    def indicator_datasets(config, periods:, resolved_params:)
      return [] if periods&.empty? || comparison_asset

      cache_read("indicator/datasets", asset.cache_fingerprint, Indicators::ChartDatasetsService::CODE, config.kind,
                 start_date, end_date, target_currency(asset), Array(periods).sort, resolved_params) do
        Indicators::ChartDatasetsService.call(
          config: config, asset_values: converted_asset_values, periods: periods, params: resolved_params,
          warmup_values: warmup_values(config, periods: periods, resolved_params: resolved_params)
        )
      end
    end

    def warmup_values(config, periods:, resolved_params:)
      count = warmup_count(config, periods, resolved_params)
      return [] unless start_date && count.positive?

      convert(asset, asset.asset_values.before(start_date).recent.limit(count).reverse)
    end

    private

    def warmup_count(config, periods, resolved_params)
      extra = config.warmup_rows(period: periods&.max, params: resolved_params)
      periods.nil? ? extra : periods.max - 1 + extra
    end

    def parse_date(date_string)
      return if date_string.blank?

      Date.parse(date_string)
    rescue ArgumentError
      nil
    end

    def resolve_comparison
      @compare_with_symbol = SymbolsNames::Successors.current(CGI.unescape(@params[:compare_with].to_s))
      return if compare_with_symbol.blank?

      @comparison_asset = Asset.find_by_symbol(compare_with_symbol)
    end

    # Empty without a day both have a price for: the chart then draws this asset alone.
    def stored_comparison
      return unless comparison_asset

      @stored_comparison ||= begin
        bars = comparison_asset.asset_values.by_date_range(start_date, end_date)
        bars.exists?(date: @stored.unscope(:order).select(:date)) ? bars : bars.none
      end
    end

    def resolve_display_currency
      requested = asset.rate? ? "" : @params[:display_currency].to_s.upcase
      return comparison_display_currency(requested) if comparison_asset
      return asset.currency if requested.blank? || requested == asset.currency

      available_currencies.include?(requested) ? requested : asset.currency
    end

    def comparison_display_currency(requested)
      requested if @params[:comparison_mode] == "1" && requested.present? && available_currencies.include?(requested)
    end

    def bar_counts
      @bar_counts ||= @stored.unscope(:order).pick(
        Arel.sql("COUNT(*)"), Arel.sql("COUNT(*) FILTER (WHERE volume > 0)")
      )
    end

    def currency_sources
      # A comparison reads every bar of both assets, so their dates need no query of their own.
      dates = comparison_asset ? asset_values.map(&:date) : @stored.pluck(:date)
      sources = [{ currency: asset.currency, dates: dates }]
      return sources if comparison_asset.nil? || comparison_asset.rate?

      sources << { currency: comparison_asset.currency, dates: comparison_asset_values.map(&:date) }
    end

    # Empty without a rate, which the next sync may bring: never cache that for a full TTL.
    def converted_window(owner, values)
      return values if target_currency(owner) == owner.currency

      cache_read("currency/converted", owner.cache_fingerprint, owner.currency, target_currency(owner),
                 start_date, end_date, skip_store_if: :empty?.to_proc) do
        convert(owner, values)
      end
    end

    def convert(owner, values)
      target = target_currency(owner)
      return values if target == owner.currency

      Currencies::ConverterService.call(asset_values: values, source_currency: owner.currency,
                                        target_currency: target)
    end

    # Two assets are compared by their closes.
    def charted_values
      return { asset_values: converted_asset_values, candles: true } if @params[:candles] && !compared?

      { asset_values: closes(asset, @stored) { converted_asset_values },
        comparison_asset: comparison_asset,
        comparison_asset_values: closes(comparison_asset, stored_comparison) { converted_comparison_values } }
    end

    # The price chart reads two columns: building a full record for every day takes over three times as long.
    def closes(owner, bars)
      return yield if owner.nil? || target_currency(owner) != owner.currency

      bars.pluck(:date, :close).map { |date, close| DailyClose.new(date, close) }
    end

    # A rate is a percentage, not an amount of money: an exchange rate means nothing to it.
    def target_currency(owner) = owner.rate? ? owner.currency : display_currency || owner.currency
  end
end
