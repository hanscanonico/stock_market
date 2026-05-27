# frozen_string_literal: true

class AssetsController < ApplicationController
  include DateParsing
  include WatchlistPreloading
  include IndicatorLoading
  include ChartPreferenceLoading

  def asset_options
    category = params[:category]
    exclude_symbol = params[:exclude]
    @filtered_assets = Asset.order(:name)
    @filtered_assets = @filtered_assets.by_type(category) if category.present? && category != "all"
    @filtered_assets = @filtered_assets.where.not(symbol: exclude_symbol) if exclude_symbol.present?
    @selected_symbol = params[:comparison_selected]
    render partial: "comparison_select", layout: false
  end

  def index
    @search_query = index_params[:search]
    @selected_category = index_params[:category] || "all"
    @categories = Asset::CATEGORIES

    assets = Asset.order(:symbol)
    assets = assets.search(@search_query) if @search_query.present?
    assets = assets.by_type(@selected_category) if @selected_category.present? && @selected_category != "all"

    @pagy, @assets = pagy(assets)
    load_watched_items
  rescue Pagy::OverflowError
    redirect_to instruments_path, status: :moved_permanently
  end

  def show
    load_data
    build_data
    load_watched_items
    @active_indicator_entries = build_active_indicator_entries
  end

  def indicator
    config = IndicatorConfig::REGISTRY.fetch(params[:kind].to_sym) { raise ActiveRecord::RecordNotFound }
    load_indicator_request_data
    gate = gate_indicator(config)
    @indicator = gate.merge(build_indicator_data(config, **gate))
    response.headers["X-Robots-Tag"] = "noindex"
    locals = @indicator.except(:warmup_values).merge(config: config)
    render partial: "indicator_controls", locals: locals, layout: false
  end

  private

  def index_params
    params.permit(:search, :category)
  end

  def show_params
    enabled = IndicatorConfig::REGISTRY.values.select(&:period_free?).map { |c| "#{c.kind}_enabled" }
    params.permit(:symbol, :kind, :start_date, :end_date, :compare_with, :display_currency, :comparison_mode,
                  *enabled, **indicator_field_permits)
  end

  def indicator_field_permits
    IndicatorConfig::REGISTRY.keys.to_h { |kind| ["#{kind}_periods", []] }.merge(
      IndicatorConfig::REGISTRY.values.select { |c| c.params.any? }
                               .to_h { |c| ["#{c.kind}_params", c.params.keys.map(&:to_s)] }
    )
  end

  def load_data
    load_asset_data
    gate_history
    gate_comparison
    load_comparison_data
    load_display_currency
    gate_currency
    convert_all_values
  end

  def load_indicator_request_data
    load_asset_data
    gate_history
    gate_comparison
    load_comparison_marker
    load_indicator_currency
    convert_indicator_main_values
  end

  def load_comparison_marker
    return if show_params[:compare_with].blank?

    @comparison_asset = Asset.find_by_symbol(CGI.unescape(show_params[:compare_with].to_s))
  end

  def load_indicator_currency
    requested = show_params[:display_currency].to_s.upcase
    sources = [{ currency: @asset.currency, asset_values: @asset_values }]
    if @comparison_asset
      comparison_values = @comparison_asset.asset_values.by_date_range(@start_date, @end_date)
      sources << { currency: @comparison_asset.currency, asset_values: comparison_values }
    end
    available = Currencies::AvailableTargetsService.with_coverage(sources: sources)
    @display_currency = if @comparison_asset
                          comparison_was_active = show_params[:comparison_mode] == "1"
                          available.include?(requested) && comparison_was_active ? requested : nil
                        else
                          available.include?(requested) ? requested : @asset.currency
                        end
  end

  def convert_indicator_main_values
    @converted_asset_values = Currencies::ConverterService.call(
      asset_values: @asset_values, source_currency: @asset.currency,
      target_currency: @display_currency || @asset.currency, start_date: @start_date, end_date: @end_date
    )
  end

  def build_data
    build_chart_data
    build_chart_options
    build_comparison_stats_if_needed
    build_price_statistics
    target_currency = @display_currency || @asset.currency
    @returns_strip = Assets::ReturnsStripService.call(asset: @asset, source_currency: @asset.currency,
                                                      target_currency: target_currency)
  end

  def gate_history
    return if can?(:view_full_history, :asset)

    min_start = 1.year.ago.to_date
    @start_date = [@start_date, min_start].max if @start_date
    @start_date ||= min_start
    @history_limited = true
  end

  def gate_comparison
    return unless params[:compare_with].present? && cannot?(:compare_chart, :asset)

    @comparison_locked = true
    params[:compare_with] = nil
  end

  def gate_currency
    return if can?(:select_currency, :asset)

    @available_currencies = []
    @currency_options = []
    params[:display_currency] = nil
  end

  def load_asset_data
    @asset = Asset.find_by_symbol!(CGI.unescape(show_params[:symbol].to_s))
    @start_date = parse_date(show_params[:start_date])
    @end_date = parse_date(show_params[:end_date])
    @assets = Asset.where.not(id: @asset.id).order(:name)
    @asset_values = @asset.asset_values.by_date_range(@start_date, @end_date)
    @asset_daily_change = @asset.daily_change_percent
    @asset_change_positive = @asset_daily_change && @asset_daily_change >= 0
  end

  def load_comparison_data
    @compare_with_symbol = CGI.unescape(show_params[:compare_with].to_s)
    return if @compare_with_symbol.blank?

    @comparison_asset = Asset.find_by_symbol(@compare_with_symbol)
    @comparison_asset_values = @comparison_asset&.asset_values&.by_date_range(@start_date, @end_date)
  end

  def load_display_currency
    requested = show_params[:display_currency].to_s.upcase

    sources = [{ currency: @asset.currency, asset_values: @asset_values }]
    sources << { currency: @comparison_asset.currency, asset_values: @comparison_asset_values } if @comparison_asset
    available = Currencies::AvailableTargetsService.with_coverage(sources: sources)

    @display_currency = if @comparison_asset
                          comparison_was_active = show_params[:comparison_mode] == "1"
                          available.include?(requested) && comparison_was_active ? requested : nil
                        else
                          available.include?(requested) ? requested : @asset.currency
                        end
    @available_currencies = available
    @currency_options = build_currency_options(available)
  end

  def build_currency_options(currencies)
    options = currencies.map { |c| ["#{ApplicationHelper::CURRENCY_UNITS.fetch(c, c)} #{c}", c] }
    @comparison_asset ? [[I18n.t("assets.show.date_filter.native_currencies"), ""], *options] : options
  end

  def convert_all_values
    @converted_asset_values = Currencies::ConverterService.call(
      asset_values: @asset_values, source_currency: @asset.currency,
      target_currency: @display_currency || @asset.currency, start_date: @start_date, end_date: @end_date
    )
    return unless @comparison_asset && @comparison_asset_values.present?

    @converted_comparison_values = Currencies::ConverterService.call(
      asset_values: @comparison_asset_values, source_currency: @comparison_asset.currency,
      target_currency: @display_currency || @comparison_asset.currency, start_date: @start_date, end_date: @end_date
    )
  end

  def build_chart_data
    @chart_data = Charts::DataBuilderService.call(
      asset: @asset,
      asset_values: @converted_asset_values,
      comparison_asset: @comparison_asset,
      comparison_asset_values: @converted_comparison_values
    )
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
end
