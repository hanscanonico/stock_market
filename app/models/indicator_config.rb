# frozen_string_literal: true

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
  keyword_init: true
) do
  def warmup_extra
    self[:warmup_extra] || 0
  end

  def paned?
    self[:paned] || false
  end
end

class << IndicatorConfig
  def ungrouped_configs
    IndicatorConfig::REGISTRY.values.select { |c| c.group.nil? }
  end

  def grouped_configs
    # group_by preserves Ruby hash insertion order, so rendered section order matches REGISTRY key order.
    IndicatorConfig::REGISTRY.values.reject { |c| c.group.nil? }.group_by(&:group)
  end
end

IndicatorConfig::REGISTRY = {
  sma: IndicatorConfig.new(
    kind: :sma,
    abbr: "SMA",
    builder: Indicators::SmaDataBuilderService,
    pro_periods: [20, 50, 100, 200],
    free_periods: [50],
    select_ability: :select_sma_period,
    view_ability: :view_sma,
    i18n_namespace: "assets.show.sma",
    color_class_prefix: "sma-color-dot--",
    teaser_key: "gates.sma_teaser",
    upgrade_key: "gates.sma_upgrade",
    group: :trend
  ),
  ema: IndicatorConfig.new(
    kind: :ema,
    abbr: "EMA",
    builder: Indicators::EmaDataBuilderService,
    pro_periods: [20, 50, 100, 200],
    free_periods: [50],
    select_ability: :select_ema_period,
    view_ability: :view_ema,
    i18n_namespace: "assets.show.ema",
    color_class_prefix: "ema-color-dot--",
    teaser_key: "gates.ema_teaser",
    upgrade_key: "gates.ema_upgrade",
    group: :trend
  ),
  rsi: IndicatorConfig.new(
    kind: :rsi,
    abbr: "RSI",
    builder: Indicators::RsiDataBuilderService,
    pro_periods: [9, 14, 21, 25],
    free_periods: [14],
    select_ability: :select_rsi_period,
    view_ability: :view_rsi,
    i18n_namespace: "assets.show.rsi",
    color_class_prefix: "rsi-color-dot--",
    teaser_key: "gates.rsi_teaser",
    upgrade_key: "gates.rsi_upgrade",
    paned: true,
    group: :momentum
  ),
  macd: IndicatorConfig.new(
    kind: :macd,
    abbr: "MACD",
    builder: Indicators::MacdDataBuilderService,
    pro_periods: [26],
    free_periods: [26],
    select_ability: :select_macd_period,
    view_ability: :view_macd,
    i18n_namespace: "assets.show.macd",
    color_class_prefix: "macd-color-dot--",
    teaser_key: "gates.macd_teaser",
    upgrade_key: "gates.macd_upgrade",
    warmup_extra: 9,
    paned: true,
    group: :momentum
  ),
  bollinger_bands: IndicatorConfig.new(
    kind: :bollinger_bands,
    abbr: "BB",
    builder: Indicators::BollingerBandsDataBuilderService,
    pro_periods: [10, 20, 50],
    free_periods: [20],
    select_ability: :select_bollinger_bands_period,
    view_ability: :view_bollinger_bands,
    i18n_namespace: "assets.show.bollinger_bands",
    color_class_prefix: "bollinger_bands-color-dot--",
    teaser_key: "gates.bollinger_bands_teaser",
    upgrade_key: "gates.bollinger_bands_upgrade",
    group: :volatility
  ),
  stochastic: IndicatorConfig.new(
    kind: :stochastic,
    abbr: "Stoch",
    builder: Indicators::StochasticDataBuilderService,
    pro_periods: [5, 9, 14, 21],
    free_periods: [14],
    select_ability: :select_stochastic_period,
    view_ability: :view_stochastic,
    i18n_namespace: "assets.show.stochastic",
    color_class_prefix: "stochastic-color-dot--",
    teaser_key: "gates.stochastic_teaser",
    upgrade_key: "gates.stochastic_upgrade",
    warmup_extra: 4,
    paned: true,
    group: :momentum
  ),
  atr: IndicatorConfig.new(
    kind: :atr,
    abbr: "ATR",
    builder: Indicators::AtrDataBuilderService,
    pro_periods: [7, 14, 21, 28],
    free_periods: [14],
    select_ability: :select_atr_period,
    view_ability: :view_atr,
    i18n_namespace: "assets.show.atr",
    color_class_prefix: "atr-color-dot--",
    teaser_key: "gates.atr_teaser",
    upgrade_key: "gates.atr_upgrade",
    warmup_extra: 28,
    paned: true,
    group: :volatility
  ),
  adx: IndicatorConfig.new(
    kind: :adx,
    abbr: "ADX",
    builder: Indicators::AdxDataBuilderService,
    pro_periods: [14, 21, 28],
    free_periods: [14],
    select_ability: :select_adx_period,
    view_ability: :view_adx,
    i18n_namespace: "assets.show.adx",
    color_class_prefix: "adx-color-dot--",
    teaser_key: "gates.adx_teaser",
    upgrade_key: "gates.adx_upgrade",
    warmup_extra: 56,
    paned: true,
    group: :trend
  )
}.freeze
