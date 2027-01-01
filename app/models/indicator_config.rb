# frozen_string_literal: true

# Definitions live in config/indicators.yml, loaded into IndicatorConfig::REGISTRY at boot.
IndicatorConfig = Struct.new(
  :kind, :abbr,
  :periods,
  :palette,
  :datasets,
  :warmup_extra,
  :paned,
  :pane,
  :group,
  :guide,
  :params,
  :calculator,
  :outputs,
  :fixed_period,
  :full_window,
  :lagging_outputs,
  :around_the_close,
  :warmup_periods,
  :default_period,
  :day_so_far, :day_before,
  :unitless,
  keyword_init: true
) do
  def warmup_extra(resolved_params)
    raw = self[:warmup_extra] || 0
    raw.respond_to?(:call) ? raw.call(resolved_params) : raw
  end

  def paned?
    self[:paned] || false
  end

  # Whether a value means the same on any asset, whatever its price, currency and volume.
  def unitless? = self[:unitless] || false

  def pane
    self[:pane] || {}
  end

  def params
    self[:params] || {}
  end

  def i18n_namespace = "assets.show.#{kind}"

  def color_for(period)
    palette.fetch(period)
  end

  def period_free?
    self[:periods].nil?
  end

  def takes_period?
    !period_free? && !self[:fixed_period]
  end

  def selectable_periods
    takes_period? ? periods.uniq.sort : []
  end

  def adjustable? = takes_period? || params.any?

  # Any period with which the live engine still reads enough bars to agree with a backtest.
  def workable_periods
    return unless takes_period?

    bars = IndicatorConfig::FULL_WINDOW - IndicatorConfig::ROW_BUFFER - warmup_extra(resolve_params)
    2..[(bars / (1 + (self[:warmup_periods] || 0))).floor, IndicatorConfig::MAX_PERIOD].min
  end

  # Whether a day in progress can be read: from its price, or from its high and low too (day_so_far: range). The others
  # need its open or volume.
  def reads_days_in_progress? = self[:day_so_far].present?

  def needs_range? = self[:day_so_far] == "range"

  # A coin's day before can be known by its close alone, which leaves out those that read its high and low
  # (day_before: range).
  def readable_from?(bar)
    return false unless reads_days_in_progress?

    needs_range? ? [bar.high, bar.low].all? : bar.day_before.nil? || self[:day_before].nil?
  end

  def full_window?
    self[:full_window] || false
  end

  # A lagging output's last value belongs to an earlier bar, so comparing it with today's series misleads.
  def alert_outputs
    outputs.except(*self[:lagging_outputs])
  end

  # An output that takes in the high or low of its own day, so the close of that day never passes it.
  def around_the_close?(output) = self[:around_the_close].include?(output.to_s)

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
    [period_rows + warmup_extra(resolve_params(params)), IndicatorConfig::MAX_WARMUP_ROWS].min
  end

  def rows_needed(period: nil, params: {})
    return IndicatorConfig::FULL_WINDOW if full_window?

    own_period = takes_period? ? period.to_i : 0
    needed = own_period + warmup_rows(period: period, params: params) + IndicatorConfig::ROW_BUFFER
    [needed, IndicatorConfig::FULL_WINDOW].min
  end

  private

  def coerce_param(value, default)
    number = default.is_a?(Integer) ? value.to_i : value.to_f
    number.positive? ? [number, IndicatorConfig::MAX_WARMUP_ROWS].min : default
  end
end

class << IndicatorConfig
  # What a newcomer can begin with comes first, apart from its group.
  STARTERS = %i[sma rsi macd bollinger_bands].freeze

  def grouped(configs = IndicatorConfig::REGISTRY.values)
    starters, others = configs.partition { |config| STARTERS.include?(config.kind) }
    { starters: starters, **others.group_by(&:group) }.compact_blank
  end

  # warmup_extra values that depend on resolved params can't be expressed in
  # YAML, so they stay here keyed by indicator kind.
  WARMUP_LAMBDAS = {
    ichimoku: ->(p) { p.fetch_values(:tenkan, :kijun, :senkou_b).max + p.fetch(:kijun) - 1 },
    keltner_channels: ->(p) { [p.fetch(:ema_period) * 4, p.fetch(:atr_period) * 8].max },
    supertrend: ->(p) { p.fetch(:atr_period) * 7 } # ATR settles over about 6-7 of its periods
  }.freeze

  def build_registry(definitions)
    definitions.each_with_object({}) do |(kind, attrs), registry|
      registry[kind.to_sym] = build_config(kind.to_sym, attrs)
    end
  end

  VERBATIM_KEYS = %w[
    abbr guide fixed_period full_window warmup_periods default_period periods paned pane day_so_far day_before
    unitless
  ].freeze

  def build_config(kind, attrs)
    new(
      **attrs.slice(*VERBATIM_KEYS).transform_keys(&:to_sym),
      kind: kind,
      group: attrs.fetch("group").to_sym,
      calculator: attrs.fetch("calculator").constantize,
      outputs: attrs.fetch("outputs"),
      lagging_outputs: attrs["lagging_outputs"] || [],
      around_the_close: attrs["around_the_close"] || [],
      warmup_extra: WARMUP_LAMBDAS[kind] || attrs["warmup_extra"],
      params: attrs["params"]&.transform_keys(&:to_sym),
      palette: attrs["palette"] || {},
      datasets: build_datasets(attrs)
    )
  end

  # An entry without datasets draws its single `value` output under its abbr.
  def build_datasets(attrs)
    (attrs["datasets"] || [{}]).map { |entry| IndicatorDataset.from_yaml(entry, abbr: attrs.fetch("abbr")) }
  end
end

# History the alert job and snapshots load per asset; must cover the longest rows_needed (TEMA 200).
IndicatorConfig::FULL_WINDOW = 1010
IndicatorConfig::ROW_BUFFER = 5
IndicatorConfig::MAX_PERIOD = 250 # a year of sessions
# Above the longest stored daily history (about 22,400 bars since 1927), so a setting that hits it
# draws what the whole history would.
IndicatorConfig::MAX_WARMUP_ROWS = 30_000

IndicatorConfig::REGISTRY = IndicatorConfig.build_registry(
  YAML.load_file(Rails.root.join("config/indicators.yml"))
).freeze
