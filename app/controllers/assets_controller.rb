# frozen_string_literal: true

class AssetsController < ApplicationController
  include WatchlistPreloading
  include IndicatorLoading
  include ChartPreferenceLoading

  before_action :redirect_encoded_symbol, only: %i[show indicator]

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
    @show = Assets::ShowPage.build(params: show_params, ability: current_ability)
    @asset = @show.asset # needed by ChartPreferenceLoading
    load_watched_items
    @active_indicator_entries = build_active_indicator_entries
  end

  def indicator
    config = IndicatorConfig::REGISTRY.fetch(params[:kind].to_sym) { raise ActiveRecord::RecordNotFound }
    result = Assets::IndicatorDataLoader.call(params: show_params, ability: current_ability)
    assign_indicator_data(result)
    gate = gate_indicator(config)
    @indicator = gate.merge(build_indicator_data(config, **gate))
    response.headers["X-Robots-Tag"] = "noindex"
    locals = @indicator.except(:warmup_values).merge(config: config)
    render partial: "indicator_controls", locals: locals, layout: false
  end

  private

  # REQUEST_URI is the raw pre-decoded path+query from the server; request.path is
  # already Rack-decoded, so we need REQUEST_URI to detect percent-encoding.
  def redirect_encoded_symbol
    raw_path = (request.env["REQUEST_URI"] || request.path).split("?").first
    # Use unescape_path (not CGI.unescape) so + is treated as a literal character
    # rather than a space, avoiding a redirect loop for paths containing +.
    decoded = Rack::Utils.unescape_path(raw_path)
    return if decoded == raw_path
    # Guard against malformed input that decodes to a protocol-relative URL
    # (e.g. %2F%2Fevil.com -> //evil.com), which would cause an UnsafeRedirectError.
    return unless decoded.start_with?("/instruments/")

    target = request.query_string.present? ? "#{decoded}?#{request.query_string}" : decoded
    redirect_to target, status: :moved_permanently
  end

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

  def assign_indicator_data(result)
    @asset                  = result.asset
    @asset_values           = result.asset_values
    @start_date             = result.start_date
    @end_date               = result.end_date
    @comparison_asset       = result.comparison_asset
    @display_currency       = result.display_currency
    @converted_asset_values = result.converted_asset_values
  end
end
