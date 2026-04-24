# frozen_string_literal: true

class AssetsController < ApplicationController
  include DateParsing
  include WatchlistPreloading

  def asset_options
    category = params[:category]
    exclude_symbol = params[:exclude]
    @filtered_assets = AllAsset.order(:name)
    @filtered_assets = @filtered_assets.by_type(category) if category.present? && category != "all"
    @filtered_assets = @filtered_assets.where.not(symbol: exclude_symbol) if exclude_symbol.present?
    @selected_symbol = params[:comparison_selected]
    render partial: "comparison_select", layout: false
  end

  def index
    @search_query = index_params[:search]
    @selected_category = index_params[:category] || "all"
    @categories = AllAsset::CATEGORIES

    assets = AllAsset.order(:symbol)
    assets = assets.search(@search_query) if @search_query.present?
    assets = assets.by_type(@selected_category) if @selected_category.present?

    @pagy, @assets = pagy(assets)
    load_watched_items
  rescue Pagy::OverflowError
    redirect_to instruments_path, status: :moved_permanently
  end

  def show
    load_data
    build_data
    load_watched_items
  end

  def indicators
    load_data
    build_sma_data
    render partial: "indicators", layout: false
  end

  private

  def index_params
    params.permit(:search, :category)
  end

  def show_params
    params.permit(:symbol, :start_date, :end_date, :compare_with, :display_currency, :comparison_mode, sma_periods: [])
  end

  def load_data
    load_asset_data
    gate_history
    gate_comparison
    load_comparison_data
    load_display_currency
    gate_currency
    convert_all_values
    gate_sma
  end

  def build_data
    build_chart_data
    build_chart_options
    build_comparison_stats_if_needed
    build_price_statistics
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

  def gate_sma
    if can?(:select_sma_period, :asset)
      @sma_periods = [20, 50, 100, 200]
      @sma_access = :pro
    elsif can?(:view_sma, :asset)
      @sma_periods = [50]
      @sma_access = :free
    else
      @sma_periods = []
      @sma_access = :none
    end
  end

  def load_asset_data
    @asset = Asset.find_by_symbol!(CGI.unescape(show_params[:symbol].to_s))
    @start_date = parse_date(show_params[:start_date])
    @end_date = parse_date(show_params[:end_date])
    @assets = AllAsset.where.not(id: @asset.id).order(:name)
    @asset_values = @asset.asset_values.by_date_range(@start_date, @end_date)
  end

  def load_comparison_data
    @compare_with_symbol = CGI.unescape(show_params[:compare_with].to_s)
    return if @compare_with_symbol.blank?

    @comparison_asset = Asset.find_by_symbol(@compare_with_symbol)
    @comparison_asset_values = @comparison_asset&.asset_values&.by_date_range(@start_date, @end_date)
  end

  def load_display_currency
    requested = show_params[:display_currency].to_s.upcase

    available = if @comparison_asset
                  CurrencyConverter.available_common_currencies(@asset.currency, @comparison_asset.currency)
                else
                  CurrencyConverter.available_target_currencies(@asset.currency)
                end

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
    @converted_asset_values = CurrencyConverter.call(
      asset_values: @asset_values, source_currency: @asset.currency,
      target_currency: @display_currency || @asset.currency, start_date: @start_date, end_date: @end_date
    )
    return unless @comparison_asset && @comparison_asset_values.present?

    @converted_comparison_values = CurrencyConverter.call(
      asset_values: @comparison_asset_values, source_currency: @comparison_asset.currency,
      target_currency: @display_currency || @comparison_asset.currency, start_date: @start_date, end_date: @end_date
    )
  end

  def build_chart_data
    @chart_data = ChartDataBuilder.call(
      asset: @asset,
      asset_values: @converted_asset_values,
      comparison_asset: @comparison_asset,
      comparison_asset_values: @converted_comparison_values
    )
  end

  def build_chart_options
    title = build_chart_title
    y_axis_label = if @comparison_asset
                     "Performance (%)"
                   else
                     unit = ApplicationHelper::CURRENCY_UNITS.fetch(@display_currency, @display_currency)
                     "Price (#{unit})"
                   end
    @chart_options = ChartOptionsBuilder.call(
      type: :stock_price,
      title: title,
      y_axis_label: y_axis_label,
      begin_at_zero: false,
      enable_zoom: true
    )
  end

  def build_chart_title
    title = "#{@asset.symbol} Price Chart"
    title += " vs #{@comparison_asset.symbol}" if @comparison_asset
    title
  end

  def build_comparison_stats_if_needed
    return unless @comparison_asset && @converted_comparison_values.present?

    @comparison_stats = AssetComparisonStatsCalculator.call(
      main_asset_values: @converted_asset_values,
      comparison_asset_values: @converted_comparison_values
    )
  end

  def load_sma_warmup
    @sma_warmup_values = []
    return unless @start_date

    @sma_warmup_values = @asset.asset_values
                               .where(date: ...@start_date)
                               .order(date: :desc)
                               .limit(200)
                               .reverse
  end

  def build_sma_data
    @sma_datasets = []
    return if @sma_periods.empty? || @comparison_asset.present?

    load_sma_warmup
    @sma_datasets = SmaDataBuilder.call(
      asset_values: @converted_asset_values,
      periods: @sma_periods,
      warmup_values: @sma_warmup_values
    )
  end

  def build_price_statistics
    return unless @converted_asset_values.size > 1

    @price_stats = PriceStatsCalculator.call(@converted_asset_values)
  end
end
