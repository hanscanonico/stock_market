# frozen_string_literal: true

class UserChartPreferencesController < ApplicationController
  # A page can outlive its session: its forms then work as a guest's do, instead of raising. Checked first,
  # because Devise makes every browser forget a member who was read before.
  protect_from_forgery with: :null_session, prepend: true

  # An order only persists through a saved preference; keep in sync with the guest-hidden drag handle in
  # shared/_indicator_pane.
  before_action :authenticate_user!, only: :reorder
  before_action :load_asset
  before_action :load_or_create_preference
  before_action :load_config, only: %i[update_params remove_indicator]

  def add_indicator
    kind = params[:kind].to_s
    @config = IndicatorConfig::REGISTRY[kind.to_sym]
    return head :unprocessable_content if @config.nil?

    # Another tab may have saved it since this page was drawn.
    entry = @preference.enabled_indicators.find { |e| e["kind"] == kind } || append_indicator_entry(@config)
    @frame_src = helpers.indicator_frame_src(@asset, @config, entry.fetch("params", {}))

    respond_to do |format|
      format.turbo_stream
    end
  end

  def remove_indicator
    kind = @config.kind.to_s
    @preference.enabled_indicators = @preference.enabled_indicators.reject { |e| e["kind"] == kind }
    @preference.save!

    respond_to do |format|
      format.turbo_stream
    end
  end

  # The form that sends them sits in the indicator's frame, which is then drawn from its own address.
  def update_params
    settings = submitted_settings
    save_settings(settings) if user_signed_in?
    redirect_to helpers.indicator_frame_src(@asset, @config, settings), status: :see_other
  end

  # The received kinds swap among the slots they hold, so the kinds not sent (overlays) keep theirs.
  def reorder
    entries = saved_entries_in_order
    moved = Array(params[:positions]).map(&:to_s).uniq.filter_map { |kind| entries.find { |e| e["kind"] == kind } }
    queue = moved.dup
    reordered = entries.map { |e| moved.include?(e) ? queue.shift : e }
    @preference.enabled_indicators = reordered.each_with_index.map { |e, i| e.merge("position" => i) }
    @preference.save!
    head :ok
  end

  private

  def saved_entries_in_order
    @preference.enabled_indicators.sort_by.with_index { |e, i| [e["position"].to_i, i] }.uniq { |e| e["kind"] }
  end

  def load_asset
    @asset = Asset.find_by_symbol!(CGI.unescape(params[:symbol].to_s))
  end

  def load_or_create_preference
    @preference = if current_user
                    current_user.chart_preferences.find_or_initialize_by(asset_id: @asset.id)
                  else
                    NullChartPreference.new
                  end
    @preference.enabled_indicators ||= []
  end

  def load_config
    @config = IndicatorConfig::REGISTRY[params.expect(:kind).to_sym]
    head :not_found if @config.nil?
  end

  def append_indicator_entry(config)
    next_position = (@preference.enabled_indicators.map { |e| e["position"].to_i }.max || -1) + 1
    entry = { "kind" => config.kind.to_s, "position" => next_position, "params" => default_params_for(config) }
    @preference.enabled_indicators = @preference.enabled_indicators + [entry]
    @preference.save!
    entry
  end

  def default_params_for(config)
    if config.period_free?
      config.params.transform_keys(&:to_s).transform_values(&:to_s)
    else
      { "periods" => [config.default_period] }
    end
  end

  # Every indicator of the page has its own form, and two of them can be sent at once.
  def save_settings(settings)
    @preference.with_lock do
      entry = @preference.enabled_indicators.find { |e| e["kind"] == @config.kind.to_s }
      next if entry.nil?

      entry["params"] = settings
      @preference.save!
    end
  end

  def submitted_settings
    return { "periods" => @config.periods & submitted_periods } unless @config.period_free?

    submitted = params["#{@config.kind}_params"]
    submitted = submitted.is_a?(ActionController::Parameters) ? submitted.permit(*@config.params.keys) : {}
    @config.resolve_params(submitted).to_h { |key, value| [key.to_s, value.to_s] }
  end

  def submitted_periods = params.permit("#{@config.kind}_periods" => []).values.flatten.map(&:to_i)
end
