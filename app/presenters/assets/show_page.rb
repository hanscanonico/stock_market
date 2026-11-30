# frozen_string_literal: true

module Assets
  class ShowPage
    include Assets::PipelineSteps
    include CachedRead

    SEO_DESCRIPTION_LENGTH = 155
    GUIDES_SHOWN = 4
    CHART_PARAMS = %i[start_date end_date compare_with display_currency comparison_mode].freeze
    ELIDING_INITIAL = /\A[aeiouhàâäéèêëîïôöùûü]/i # French "de" → "d'" before a vowel or mute h

    def self.build(params:, ability:)
      new(params: params, ability: ability)
    end

    attr_reader :asset, :asset_values,
                :asset_daily_change, :asset_change_positive,
                :start_date, :end_date,
                :compare_with_symbol, :comparison_asset, :comparison_asset_values,
                :display_currency, :available_currencies, :currency_options,
                :converted_asset_values, :converted_comparison_values,
                :chart_options,
                :comparison_stats, :price_stats,
                :history_limited

    def initialize(params:, ability:)
      @params = params
      @ability = ability
      build!
    end

    def comparison_choices = [comparison_asset].compact

    def chart_data
      @chart_data ||= Charts::DataBuilderService.call(
        asset: @asset,
        asset_values: @converted_asset_values,
        comparison_asset: @comparison_asset,
        comparison_asset_values: @converted_comparison_values
      )
    end

    def returns_strip
      return @returns_strip if defined?(@returns_strip)

      @returns_strip = Assets::ReturnsStripService.call(
        asset: @asset, source_currency: @asset.currency, target_currency: @display_currency || @asset.currency
      )
    end

    def chart_params
      @params.to_h.symbolize_keys.slice(*CHART_PARAMS).compact_blank
    end

    def about_text
      return @about_text if defined?(@about_text)

      @about_text = asset.description_for(I18n.locale)&.body
    end

    def about_title
      name = asset.processed_name
      key = name.match?(ELIDING_INITIAL) ? "assets.show.about.title_elided" : "assets.show.about.title"
      I18n.t(key, name: name)
    end

    def about_paragraphs
      about_text.to_s.split(/\n\s*\n/).map(&:strip).compact_blank
    end

    def guides
      @guides ||= Article.mentioning(asset.symbol).first(GUIDES_SHOWN)
    end

    def related_instruments
      @related_instruments ||= Assets::RelatedInstrumentsService.call(asset: asset)
    end

    def seo_description
      return about_text.squish.truncate(SEO_DESCRIPTION_LENGTH, separator: " ") if about_text

      I18n.t("seo.asset.description", name: asset.name, symbol: asset.symbol)
    end

    def data_points_count
      asset_values.size
    end

    def delta_css_class
      asset_change_positive ? "is-positive" : "is-negative"
    end

    def delta_arrow
      asset_change_positive ? "▲" : "▼"
    end

    def delta_sign
      asset_change_positive ? "+" : ""
    end

    def price_date
      asset.current_price_date
    end
    alias delta_date price_date

    # Whether a reorderable block has anything to show. Lets the view skip empty
    # draggable wrappers (e.g. no returns data, or no active comparison).
    def block_visible?(key)
      case key.to_s
      when "returns" then returns_strip.present?
      when "comparison" then comparison_asset.present? && comparison_asset_values.present? && comparison_stats.present?
      else true
      end
    end

    def returns_cell_css_class(value)
      value >= 0 ? "pos" : "neg"
    end

    def formatted_return(value)
      format("%+.2f%%", value)
    end

    private

    def build!
      load_asset_data
      gate_history
      gate_comparison
      load_comparison_data
      load_display_currency
      gate_currency
      convert_all_values
      build_chart_options
      build_comparison_stats_if_needed
      build_price_statistics
    end

    def load_comparison_data
      return if @compare_with_blocked

      @compare_with_symbol = CGI.unescape(@params[:compare_with].to_s)
      return if @compare_with_symbol.blank?

      @comparison_asset = Asset.find_by_symbol(@compare_with_symbol)
      @comparison_asset_values = @comparison_asset&.asset_values&.by_date_range(@start_date, @end_date)
    end

    def load_display_currency
      result = Currencies::DisplayCurrencyResolverService.call(
        requested: @params[:display_currency].to_s.upcase,
        asset: @asset,
        asset_values: @asset_values,
        comparison_asset: @comparison_asset,
        comparison_values: @comparison_asset_values,
        comparison_mode: @params[:comparison_mode] == "1"
      )
      @display_currency = result.display_currency
      @available_currencies = result.available_currencies
      @currency_options = build_currency_options(result.available_currencies)
    end

    def gate_currency
      super
      return if @ability.can?(:select_currency, :asset)

      @available_currencies = []
      @currency_options = []
    end

    def convert_all_values
      @converted_asset_values = convert_values(@asset, @asset_values)
      return unless @comparison_asset && @comparison_asset_values.present?

      @converted_comparison_values = convert_values(@comparison_asset, @comparison_asset_values)
    end

    # Never cache ConverterService's raw input (returned without FX data). Keep the key in sync with
    # Assets::IndicatorDataLoader.
    def convert_values(asset, asset_values)
      target = @display_currency || asset.currency
      return asset_values if target == asset.currency

      cache_read("currency/converted", asset.cache_fingerprint, asset.currency, target, @start_date, @end_date,
                 skip_store_if: ->(result) { result.equal?(asset_values) }) do
        Currencies::ConverterService.call(
          asset_values: asset_values, source_currency: asset.currency,
          target_currency: target, start_date: @start_date, end_date: @end_date
        )
      end
    end

    def build_chart_options
      title = "#{@asset.symbol} Price Chart#{" vs #{@comparison_asset.symbol}" if @comparison_asset}"
      unit = ApplicationHelper::CURRENCY_UNITS.fetch(@display_currency, @display_currency)
      y_axis_label = @comparison_asset ? "Performance (%)" : "Price (#{unit})"
      @chart_options = Charts::OptionsBuilderService.call(
        type: :stock_price,
        title: title,
        y_axis_label: y_axis_label,
        begin_at_zero: false,
        enable_zoom: true
      )
    end

    def build_comparison_stats_if_needed
      return unless @comparison_asset && @converted_comparison_values.present?

      @comparison_stats = Assets::ComparisonStatsService.call(
        main_asset_values: @converted_asset_values,
        comparison_asset_values: @converted_comparison_values
      )
    end

    def build_price_statistics
      return unless @converted_asset_values.size > 1

      @price_stats = Assets::Value.price_stats(@converted_asset_values)
    end

    def build_currency_options(currencies)
      options = currencies.map { |c| ["#{ApplicationHelper::CURRENCY_UNITS.fetch(c, c)} #{c}", c] }
      @comparison_asset ? [[I18n.t("assets.show.date_filter.native_currencies"), ""], *options] : options
    end
  end
end
