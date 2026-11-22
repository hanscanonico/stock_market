# frozen_string_literal: true

class AssetsController < ApplicationController
  include WatchlistPreloading
  include IndicatorLoading
  include ChartPreferenceLoading
  include LayoutPreferenceLoading
  include UrlPathEncoding

  before_action :redirect_encoded_symbol, only: %i[show indicator chart]

  def asset_options
    @filtered_assets = Asset.order(:name).in_category(params[:category]).excluding_symbol(params[:exclude])
    @selected_symbol = params[:comparison_selected]

    respond_to do |format|
      format.html { render partial: "comparison_select", layout: false }
      format.json { render json: @filtered_assets.map { |asset| { value: asset.symbol, text: asset.processed_name } } }
    end
  end

  def index
    return redirect_to_full_listing if unknown_category?

    @search_query = index_params[:search]
    @selected_category = index_params[:category] || "all"
    @categories = Asset::CATEGORIES
    @show_home_hero = guest_on_unfiltered_home?

    assets = Asset.order(:symbol)
    assets = assets.search(@search_query) if @search_query.present?
    assets = assets.in_category(@selected_category)

    @pagy, @assets = pagy(assets, raise_range_error: true)
    @listing_canonical = root_url(page: (@pagy.page if @pagy.page > 1))
    load_watched_items
  rescue Pagy::RangeError
    redirect_to instruments_path(index_params)
  end

  def show
    @show = Assets::ShowPage.build(params: show_params, ability: current_ability)
    @asset = @show.asset # needed by ChartPreferenceLoading
    load_watched_items
    @active_indicator_entries = build_active_indicator_entries
    @block_order = build_block_order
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

  def chart
    show = Assets::ShowPage.build(params: show_params, ability: current_ability)
    response.headers["X-Robots-Tag"] = "noindex"
    render json: show.chart_data
  end

  private

  def guest_on_unfiltered_home?
    !user_signed_in? && helpers.current_page?(root_path) && @search_query.blank? && @selected_category == "all"
  end

  # /instruments/CL%3DF → /instruments/CL=F, and a retired symbol to its successor. Puma leaves PATH_INFO
  # percent-encoded, so request.path still shows the raw symbol segment (also for nested paths like indicators).
  def redirect_encoded_symbol
    canonical_symbol = encode_path_segment(SymbolsNames::Successors.current(params[:symbol]))
    parts = LocalizedPath.for(request.path, :en).split("/", 4) # ["", "instruments", SYMBOL, "rest"] or shorter
    return if parts[2] == canonical_symbol

    # Rebuilt from segments, not String#sub — a symbol may contain regex metacharacters.
    parts[2] = canonical_symbol
    corrected_path = LocalizedPath.for(parts.join("/"), I18n.locale)
    target = request.query_string.present? ? "#{corrected_path}?#{request.query_string}" : corrected_path
    # Rails' redirect validation normalises %5E→^ then rejects it. Not an open redirect: the target is
    # built only from request.path segments.
    redirect_to target, status: :moved_permanently, allow_other_host: true
  end

  def index_params
    params.permit(:search, :category)
  end

  def unknown_category?
    category = index_params[:category]
    category.present? && Asset::CATEGORIES.exclude?(category) && category != "all"
  end

  def redirect_to_full_listing
    redirect_to instruments_path(index_params.except(:category)), status: :moved_permanently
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
