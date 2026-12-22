# frozen_string_literal: true

class UserChartPreferencesController < ApplicationController
  # Reorder and param changes only persist through a saved preference, so they are signed-in only;
  # keep in sync with the guest-hidden drag handle in shared/_indicator_pane.
  before_action :authenticate_user!, only: %i[update_params reorder]
  before_action :load_asset
  before_action :load_or_create_preference
  before_action :load_config, only: %i[update_params remove_indicator]

  def add_indicator
    kind = params[:kind].to_s
    @config = IndicatorConfig::REGISTRY[kind.to_sym]
    return head :unprocessable_content if @config.nil?

    # Another tab may have saved it since this page was drawn.
    entry = @preference.enabled_indicators.find { |e| e["kind"] == kind } || append_indicator_entry(@config)
    @frame_src = indicator_frame_src(@config, entry.fetch("params", {}))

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

  def update_params
    kind = @config.kind.to_s
    new_params = build_indicator_params(@config)
    @preference.enabled_indicators = @preference.enabled_indicators.map do |e|
      e["kind"] == kind ? e.merge("params" => new_params) : e
    end
    @preference.save!
    head :ok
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

  def indicator_frame_src(config, saved_params)
    indicator_instrument_path(
      @asset.symbol,
      kind: config.kind,
      start_date: params[:start_date],
      end_date: params[:end_date],
      display_currency: params[:display_currency],
      comparison_mode: params[:comparison_mode],
      **helpers.indicator_src_params(config, saved_params)
    )
  end

  def default_params_for(config)
    if config.period_free?
      config.params.transform_keys(&:to_s).transform_values(&:to_s)
    else
      { "periods" => [config.default_period] }
    end
  end

  def build_indicator_params(config)
    if config.period_free?
      submitted = submitted_indicator_params(config)
      config.params.to_h { |key, default| [key.to_s, (submitted[key].presence || default).to_s] }
    else
      periods = Array(params[:periods]).map(&:to_i).select(&:positive?) & config.periods
      { "periods" => periods }
    end
  end

  def submitted_indicator_params(config)
    submitted = params[:indicator_params]
    submitted.is_a?(ActionController::Parameters) ? submitted.permit(*config.params.keys) : {}
  end
end
