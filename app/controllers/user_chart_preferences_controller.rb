# frozen_string_literal: true

class UserChartPreferencesController < ApplicationController
  # Guests may add and remove indicators — those only mutate the chart for the
  # current page. Reordering and param changes take effect solely through a
  # saved preference, so they stay signed-in only; the pane drag handle in
  # shared/_indicator_pane is hidden for guests to match.
  before_action :authenticate_user!, only: %i[update_params reorder]
  before_action :load_asset
  before_action :load_or_create_preference
  before_action :load_config, only: %i[update_params remove_indicator]

  def add_indicator
    kind = params[:kind].to_s
    @config = IndicatorConfig::REGISTRY[kind.to_sym]
    return head :unprocessable_entity if @config.nil?
    return head :forbidden if cannot?(@config.view_ability, :asset)

    return head :ok if @preference.enabled_indicators.any? { |e| e["kind"] == kind }

    entry = append_indicator_entry(@config)
    @frame_src = indicator_frame_src(@config, entry["params"])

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
    return head :forbidden if cannot?(@config.view_ability, :asset)

    kind = @config.kind.to_s
    new_params = build_indicator_params(@config)
    @preference.enabled_indicators = @preference.enabled_indicators.map do |e|
      e["kind"] == kind ? e.merge("params" => new_params) : e
    end
    @preference.save!
    head :ok
  end

  def reorder
    positions = Array(params[:positions]).map(&:to_s)
                                         .select { |k| IndicatorConfig::REGISTRY.key?(k.to_sym) }
    updated = @preference.enabled_indicators.map do |e|
      idx = positions.index(e["kind"])
      idx ? e.merge("position" => idx) : e
    end
    @preference.enabled_indicators = updated
    @preference.save!
    head :ok
  end

  private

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
    @config = IndicatorConfig::REGISTRY[params[:kind].to_sym]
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
      allowed = can?(config.select_ability, :asset) ? config.pro_periods : config.free_periods
      { "periods" => [allowed.first] }
    end
  end

  def build_indicator_params(config)
    if config.period_free?
      config.params.keys.each_with_object({}) do |key, out|
        val = params.dig(:indicator_params, key.to_s)
        out[key.to_s] = val.present? ? val.to_s : config.params[key].to_s
      end
    else
      allowed = can?(config.select_ability, :asset) ? config.pro_periods : config.free_periods
      periods = Array(params[:periods]).map(&:to_i).select(&:positive?) & allowed
      { "periods" => periods }
    end
  end
end
