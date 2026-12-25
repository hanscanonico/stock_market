# frozen_string_literal: true

class AssetsController < ApplicationController
  include WatchlistLookup
  include IndicatorLoading
  include ChartPreferenceLoading
  include LayoutPreferenceLoading
  include UrlPathEncoding
  include QuoteRequests

  before_action :redirect_encoded_symbol, only: %i[show indicator chart]
  rescue_from ActiveRecord::RecordNotFound, with: :redirect_other_spelling

  def asset_options
    asked = params.permit(:category, :exclude, :comparison_selected)
    @filtered_assets = Asset.in_category(asked[:category]).excluding_symbol(asked[:exclude]).in_name_order
    @selected_symbol = asked[:comparison_selected]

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
    load_home_page if unfiltered_home?

    @list_order = Assets::ListOrder.new(index_params[:sort])
    # The home page's title and hero don't fit a filtered list, so its filters open /instruments whole.
    @list_frame = helpers.current_page?(root_path) ? "_top" : "assets_content"

    assets = @list_order.apply(Asset.search(@search_query).in_category(@selected_category))
    @pagy, @assets = pagy(assets)
    # Ranked by the change of the last close, so the rows show that one.
    @list = LiveQuotes::PriceList.new(@assets, live: @list_order.sort.nil?)
    @suggestions = @assets.any? ? [] : Assets::SearchSuggestionsService.call(query: @search_query)
    @listing_canonical = root_url(page: (@pagy.page if @pagy.page > 1))
    ask_for_listed_prices
  end

  def show
    # A copy kept by the browser would bring back the settings a member has since changed.
    no_store if user_signed_in?
    @show = Assets::ShowPage.build(window: chart_window, range: params[:range] || Assets::ChartRange::DEFAULT)
    ask_as_the_page_opens { ask_for_instrument(@show.live_price) }
    @active_indicator_entries = build_active_indicator_entries(@show.asset)
    @pane_configs = build_pane_configs(@active_indicator_entries)
    @block_order = build_block_order
  end

  def indicator
    config = IndicatorConfig::REGISTRY.fetch(params.expect(:kind).to_sym) { raise ActiveRecord::RecordNotFound }
    window = chart_window
    selection = indicator_selection(config)
    datasets = window.indicator_datasets(config, **selection)
    response.headers["X-Robots-Tag"] = "noindex"
    render partial: "indicator_controls", layout: false,
           locals: { asset: window.asset, config: config, datasets: datasets, **selection }
  end

  def chart
    response.headers["X-Robots-Tag"] = "noindex"
    render json: chart_window.chart_data
  end

  private

  def load_home_page
    @markets = LiveQuotes::Markets.build
    @show_home_hero = !user_signed_in?
    @claude = Arena::ClaudePage.build if @show_home_hero
  end

  def ask_for_listed_prices
    ask_as_the_page_opens { ask_for_list(*[@markets, @list].compact) }
  end

  def unfiltered_home?
    helpers.current_page?(root_path) && @search_query.blank? && @selected_category == "all"
  end

  # /instruments/CL%3DF → /instruments/CL=F, and a retired symbol to its successor. Puma leaves PATH_INFO
  # percent-encoded, so request.path still shows the raw symbol segment (also for nested paths like indicators).
  def redirect_encoded_symbol
    redirect_to_symbol(SymbolsNames::Successors.current(params[:symbol]))
  end

  def redirect_other_spelling(not_found)
    asset = Asset.spelled_otherwise(params[:symbol]) or raise not_found
    redirect_to_symbol(asset.symbol)
  end

  def redirect_to_symbol(symbol)
    canonical_symbol = encode_path_segment(symbol)
    parts = LocalizedPath.for(request.path, :en).split("/", 4) # ["", "instruments", SYMBOL, "rest"] or shorter
    return if parts[2] == canonical_symbol

    # Rebuilt from segments, not String#sub — a symbol may contain regex metacharacters.
    parts[2] = canonical_symbol
    # I18n.locale is English again by the time an unknown symbol is rescued.
    corrected_path = LocalizedPath.for(parts.join("/"), LocalizedPath.locale(request.path))
    target = request.query_string.present? ? "#{corrected_path}?#{request.query_string}" : corrected_path
    # Rails' redirect validation normalises %5E→^ then rejects it. Not an open redirect: the target is
    # built only from request.path segments.
    redirect_to target, status: :moved_permanently, allow_other_host: true
  end

  def index_params
    params.permit(:search, :category, :sort)
  end

  def unknown_category?
    category = index_params[:category]
    category.present? && Asset::CATEGORIES.exclude?(category) && category != "all"
  end

  def redirect_to_full_listing
    redirect_to instruments_path(index_params.except(:category)), status: :moved_permanently
  end

  def chart_window
    Assets::ChartWindow.resolve(params: show_params)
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
end
