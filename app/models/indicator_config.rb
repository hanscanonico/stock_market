# frozen_string_literal: true

# Value object describing a single technical indicator. The full set of ~48
# definitions lives as data in config/indicators.yml and is loaded into
# IndicatorConfig::REGISTRY at boot. The lookup API (REGISTRY[:sma],
# REGISTRY.values, .grouped_configs, …) is unchanged.
IndicatorConfig = Struct.new(
  :kind, :abbr, :builder,
  :pro_periods, :free_periods,
  :select_ability, :view_ability,
  :i18n_namespace,
  :color_class_prefix,
  :teaser_key, :upgrade_key,
  :warmup_extra,
  :paned,
  :group,
  :params,
  :calculator,
  :alert_metrics,
  keyword_init: true
) do
  def warmup_extra(resolved_params = {})
    raw = self[:warmup_extra] || 0
    raw.respond_to?(:call) ? raw.call(resolved_params) : raw
  end

  def paned?
    self[:paned] || false
  end

  def params
    self[:params] || {}
  end

  def period_free?
    self[:pro_periods].nil?
  end
end

class << IndicatorConfig
  def ungrouped_configs
    IndicatorConfig::REGISTRY.values.select { |c| c.group.nil? }
  end

  def grouped_configs
    IndicatorConfig::REGISTRY.values.reject { |c| c.group.nil? }.group_by(&:group)
  end

  # warmup_extra values that depend on resolved params can't be expressed in
  # YAML, so they stay here keyed by indicator kind.
  WARMUP_LAMBDAS = {
    ichimoku: ->(p) { p.fetch(:senkou_b, 52).to_i + p.fetch(:kijun, 26).to_i - 1 },
    keltner_channels: ->(p) { p.fetch(:ema_period, 20).to_i + p.fetch(:atr_period, 10).to_i - 2 }
  }.freeze

  def build_registry(definitions)
    definitions.each_with_object({}) do |(kind, attrs), registry|
      registry[kind.to_sym] = build_config(kind.to_sym, attrs)
    end
  end

  def build_config(kind, attrs)
    new(
      kind: kind,
      abbr: attrs["abbr"],
      builder: attrs["builder"].constantize,
      calculator: attrs["calculator"]&.constantize,
      alert_metrics: attrs["alert_metrics"],
      pro_periods: attrs["pro_periods"],
      free_periods: attrs["free_periods"],
      select_ability: attrs["select_ability"]&.to_sym,
      view_ability: attrs["view_ability"]&.to_sym,
      i18n_namespace: attrs["i18n_namespace"],
      color_class_prefix: attrs["color_class_prefix"],
      teaser_key: attrs["teaser_key"],
      upgrade_key: attrs["upgrade_key"],
      warmup_extra: WARMUP_LAMBDAS[kind] || attrs["warmup_extra"],
      paned: attrs["paned"],
      group: attrs["group"]&.to_sym,
      params: attrs["params"]&.transform_keys(&:to_sym)
    )
  end
end

IndicatorConfig::REGISTRY = IndicatorConfig.build_registry(
  YAML.load_file(Rails.root.join("config/indicators.yml"))
).freeze
