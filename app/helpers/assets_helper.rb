# frozen_string_literal: true

module AssetsHelper
  def category_display_name(category)
    I18n.t("categories.#{category}", default: category.to_s.titleize)
  end

  def indicator_src_params(config, saved_params)
    kind = config.kind.to_s
    if config.period_free?
      out = { "#{kind}_enabled": "1" }
      out[:"#{kind}_params"] = saved_params.except("periods") if config.params.any? && saved_params.any?
      out
    else
      periods = saved_params.fetch("periods", [config.default_period_in(config.free_periods || [])].compact)
      { "#{kind}_periods": periods }
    end
  end
end
