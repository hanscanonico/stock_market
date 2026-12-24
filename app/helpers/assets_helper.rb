# frozen_string_literal: true

module AssetsHelper
  def category_display_name(category)
    I18n.t("categories.#{category}", default: category.to_s.titleize)
  end

  def returns_label(cell) = cell[:year] || t("periods.#{cell[:label]}")
  def return_change(cell, points:) = cell[points ? :difference : :value].round(2)

  def indicator_search_words(configs)
    configs.map { |config| "#{t("#{config.i18n_namespace}.title")} #{config.abbr}" }.join(" ").downcase
  end

  def indicator_frame_src(asset, config, saved_params)
    window = params.permit(:start_date, :end_date, :display_currency).to_h.symbolize_keys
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
