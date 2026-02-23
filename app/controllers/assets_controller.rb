# frozen_string_literal: true

class AssetsController < ApplicationController
  include DateParsing

  def index
    @search_query = index_params[:search]
    @selected_category = index_params[:category] || "all"
    @categories = AllAsset::CATEGORIES

    assets = AllAsset.order(:symbol)
    assets = assets.search(@search_query) if @search_query.present?
    assets = assets.by_type(@selected_category) if @selected_category.present?

    @pagy, @assets = pagy(assets)
  end

  def show
    load_data
    build_data
  end

  private

  def index_params
    params.permit(:search, :category)
  end

  def show_params
    params.permit(:symbol, :start_date, :end_date, :compare_with)
  end

  def load_data
    load_asset_data
    load_comparison_data
  end

  def build_data
    build_chart_data
    build_chart_options
    build_comparison_stats_if_needed
    build_price_statistics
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

  def build_chart_data
    @chart_data = ChartDataBuilder.new(
      asset: @asset,
      asset_values: @asset_values,
      comparison_asset: @comparison_asset,
      comparison_asset_values: @comparison_asset_values
    ).call
  end

  def build_chart_options
    title = build_chart_title
    @chart_options = ChartOptionsBuilder.call(
      type: :stock_price,
      title: title,
      y_axis_label: "Price ($)",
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
    return unless @comparison_asset && @comparison_asset_values.present?

    @comparison_stats = AssetComparisonStatsCalculator.new(
      main_asset_values: @asset_values,
      comparison_asset_values: @comparison_asset_values
    ).call
  end

  def build_price_statistics
    return unless @asset_values.size > 1

    @price_stats = PriceStatsCalculator.call(@asset_values)
  end
end
