# frozen_string_literal: true

module AssetsHelper
  def category_display_name(category)
    I18n.t("categories.#{category}", default: category.to_s.titleize)
  end

  def returns_label(cell) = cell[:year] || t("periods.#{cell[:label]}")
  def return_change(cell, points:) = cell[points ? :difference : :value].round(2)

  # Four figures at most: a phone has no room for "+228.25%", and ten years of a stock can come to +25,000%.
  def written_return(change, points:)
    return signed_change(change, points: points) if points || change < 100

    "+#{number_with_precision(change, precision: change < 1000 ? 1 : 0, delimiter: ',')}%"
  end

  # Whatever else the visitor chose stays: a comparison, a currency, indicators.
  def chart_range_path(asset, range)
    kept = request.query_parameters.except("start_date", "end_date", "commit").compact_blank
    instrument_path(asset.symbol, params: kept.merge("range" => range))
  end

  def chart_source(show)
    return { chart_data: show.chart_data } if show.chart_in_page?

    { chart_url: chart_instrument_path(show.asset.symbol, **show.chart_params) }
  end

  def indicator_search_words(configs)
    configs.map { |config| "#{t("#{config.i18n_namespace}.title")} #{config.abbr}" }.join(" ").downcase
  end

  def indicator_frame_src(asset, config, saved_params, window: nil)
    window ||= params.permit(:start_date, :end_date, :display_currency).to_h.symbolize_keys
    indicator_instrument_path(asset.symbol, kind: config.kind, **window, **indicator_src_params(config, saved_params))
  end

  # A member's settings are saved before they are drawn.
  def indicator_form_options(asset, config)
    return { url: indicator_instrument_path(asset.symbol, kind: config.kind), method: :get } unless user_signed_in?

    { url: chart_preference_update_params_instrument_path(asset.symbol, kind: config.kind), method: :patch }
  end

  private

  def indicator_src_params(config, saved_params)
    kind = config.kind.to_s
    if config.period_free?
      out = { "#{kind}_enabled": "1" }
      out[:"#{kind}_params"] = saved_params.except("periods") if config.params.any? && saved_params.any?
      out
    else
      periods = saved_params.fetch("periods", [config.default_period])
      { "#{kind}_periods": periods }
    end
  end
end
