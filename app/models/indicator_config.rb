# frozen_string_literal: true

# Definitions live in config/indicators.yml, loaded into IndicatorConfig::REGISTRY at boot.
IndicatorConfig = Struct.new(
  :kind, :abbr, :builder,
  :pro_periods, :free_periods,
  :select_ability, :view_ability,
  :i18n_namespace,
  :color_class_prefix,
  :teaser_key, :upgrade_key,
  :warmup_extra,
  :paned,
  :pane,
  :group,
  :params,
  :calculator,
  :outputs,
  :fixed_period,
  :full_window,
  :lagging_outputs,
  :warmup_periods,
  keyword_init: true
) do
  def warmup_extra(resolved_params = {})
    raw = self[:warmup_extra] || 0
    raw.respond_to?(:call) ? raw.call(resolved_params) : raw
  end

  def paned?
    self[:paned] || false
  end

  def pane
    self[:pane] || {}
  end

  def params
    self[:params] || {}
  end

  def period_free?
    self[:pro_periods].nil?
  end

  def takes_period?
    !period_free? && !self[:fixed_period]
  end

  def selectable_periods
    takes_period? ? pro_periods.uniq.sort : []
  end

  def full_window?
    self[:full_window] || false
  end

  # A lagging output's last value belongs to an earlier bar, so comparing it with today's series misleads.
  def alert_outputs
    outputs.except(*self[:lagging_outputs])
  end

  def resolve_params(submitted = {})
    submitted = submitted.to_h.stringify_keys
    params.to_h do |key, default|
      value = submitted[key.to_s]
      [key, value.present? ? coerce_param(value, default) : default]
    end
  end

  def compute(asset_values:, warmup_values: [], period: nil, params: {})
    inputs = { asset_values: asset_values, warmup_values: warmup_values }
    inputs[:period] = period if takes_period? && period
    inputs[:params] = resolve_params(params) if self.params.any?
    calculator.call(**inputs)
  end

  # Smoothed series settle over a multiple of their period, so warmup_periods scales with it.
  def warmup_rows(period: nil, params: {})
    period_rows = takes_period? ? (period.to_i * (self[:warmup_periods] || 0)).ceil : 0
    period_rows + warmup_extra(resolve_params(params))
  end

  def rows_needed(period: nil, params: {})
    return IndicatorConfig::FULL_WINDOW if full_window?

    own_period = takes_period? ? period.to_i : 0
    needed = own_period + warmup_rows(period: period, params: params) + IndicatorConfig::ROW_BUFFER
    [needed, IndicatorConfig::FULL_WINDOW].min
  end

  private

  def coerce_param(value, default)
    default.is_a?(Integer) ? value.to_i : value.to_f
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
    keltner_channels: ->(p) { (p.fetch(:ema_period, 20).to_i * 2) + p.fetch(:atr_period, 10).to_i - 2 },
    supertrend: ->(p) { p.fetch(:atr_period, 10).to_i * 7 } # ATR settles over about 6-7 of its periods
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
      calculator: attrs.fetch("calculator").constantize,
      outputs: attrs.fetch("outputs"),
      fixed_period: attrs["fixed_period"],
      full_window: attrs["full_window"],
      lagging_outputs: attrs["lagging_outputs"] || [],
      warmup_periods: attrs["warmup_periods"],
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
      pane: attrs["pane"],
      group: attrs["group"]&.to_sym,
      params: attrs["params"]&.transform_keys(&:to_sym)
    )
  end
end

# History the alert job and snapshots load per asset; must cover the longest rows_needed (TEMA 200).
IndicatorConfig::FULL_WINDOW = 1010
IndicatorConfig::ROW_BUFFER = 5

IndicatorConfig::REGISTRY = IndicatorConfig.build_registry(
  YAML.load_file(Rails.root.join("config/indicators.yml"))
).freeze
