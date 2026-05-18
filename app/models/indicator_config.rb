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
  :params,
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
  ),
  parabolic_sar: IndicatorConfig.new(
    kind: :parabolic_sar,
    abbr: "PSAR",
    builder: Indicators::ParabolicSarDataBuilderService,
    pro_periods: nil,
    free_periods: nil,
    view_ability: :view_parabolic_sar,
    i18n_namespace: "assets.show.parabolic_sar",
    color_class_prefix: "parabolic_sar-color-dot--",
    teaser_key: "gates.parabolic_sar_teaser",
    upgrade_key: "gates.parabolic_sar_upgrade",
    paned: false,
    group: :trend,
    params: { step: 0.02, max: 0.2 }
  ),
  ichimoku: IndicatorConfig.new(
    kind: :ichimoku,
    abbr: "Ichimoku",
    builder: Indicators::IchimokuDataBuilderService,
    pro_periods: nil,
    free_periods: nil,
    view_ability: :view_ichimoku,
    i18n_namespace: "assets.show.ichimoku",
    color_class_prefix: "ichimoku-color-dot--",
    teaser_key: "gates.ichimoku_teaser",
    upgrade_key: "gates.ichimoku_upgrade",
    paned: false,
    group: :trend,
    params: { tenkan: 9, kijun: 26, senkou_b: 52 },
    warmup_extra: ->(p) { p.fetch(:senkou_b, 52).to_i + p.fetch(:kijun, 26).to_i - 1 }
  ),
  cci: IndicatorConfig.new(
    kind: :cci,
    abbr: "CCI",
    builder: Indicators::CciDataBuilderService,
    pro_periods: [14, 20, 50],
    free_periods: [20],
    select_ability: :select_cci_period,
    view_ability: :view_cci,
    i18n_namespace: "assets.show.cci",
    color_class_prefix: "cci-color-dot--",
    teaser_key: "gates.cci_teaser",
    upgrade_key: "gates.cci_upgrade",
    paned: true,
    group: :momentum
  ),
  obv: IndicatorConfig.new(
    kind: :obv,
    abbr: "OBV",
    builder: Indicators::ObvDataBuilderService,
    pro_periods: nil,
    free_periods: nil,
    view_ability: :view_obv,
    i18n_namespace: "assets.show.obv",
    color_class_prefix: "obv-color-dot--",
    teaser_key: "gates.obv_teaser",
    upgrade_key: "gates.obv_upgrade",
    paned: true,
    group: :volume
  ),
  mfi: IndicatorConfig.new(
    kind: :mfi,
    abbr: "MFI",
    builder: Indicators::MfiDataBuilderService,
    pro_periods: [9, 14, 21],
    free_periods: [14],
    select_ability: :select_mfi_period,
    view_ability: :view_mfi,
    i18n_namespace: "assets.show.mfi",
    color_class_prefix: "mfi-color-dot--",
    teaser_key: "gates.mfi_teaser",
    upgrade_key: "gates.mfi_upgrade",
    paned: true,
    group: :volume
  ),
  williams_r: IndicatorConfig.new(
    kind: :williams_r,
    abbr: "%R",
    builder: Indicators::WilliamsRDataBuilderService,
    pro_periods: [9, 14, 21, 28],
    free_periods: [14],
    select_ability: :select_williams_r_period,
    view_ability: :view_williams_r,
    i18n_namespace: "assets.show.williams_r",
    color_class_prefix: "williams_r-color-dot--",
    teaser_key: "gates.williams_r_teaser",
    upgrade_key: "gates.williams_r_upgrade",
    paned: true,
    group: :momentum
  ),
  vwap: IndicatorConfig.new(
    kind: :vwap,
    abbr: "VWAP",
    builder: Indicators::VwapDataBuilderService,
    pro_periods: nil,
    free_periods: nil,
    view_ability: :view_vwap,
    i18n_namespace: "assets.show.vwap",
    color_class_prefix: "vwap-color-dot--",
    teaser_key: "gates.vwap_teaser",
    upgrade_key: "gates.vwap_upgrade",
    paned: false,
    group: :volume
  ),
  keltner_channels: IndicatorConfig.new(
    kind: :keltner_channels,
    abbr: "KC",
    builder: Indicators::KeltnerChannelsDataBuilderService,
    pro_periods: nil,
    free_periods: nil,
    view_ability: :view_keltner_channels,
    i18n_namespace: "assets.show.keltner_channels",
    color_class_prefix: "keltner_channels-color-dot--",
    teaser_key: "gates.keltner_channels_teaser",
    upgrade_key: "gates.keltner_channels_upgrade",
    paned: false,
    group: :volatility,
    params: { ema_period: 20, atr_period: 10, multiplier: 2.0 },
    warmup_extra: ->(p) { p.fetch(:ema_period, 20).to_i + p.fetch(:atr_period, 10).to_i - 2 }
  ),
  aroon: IndicatorConfig.new(
    kind: :aroon,
    abbr: "Aroon",
    builder: Indicators::AroonDataBuilderService,
    pro_periods: [14, 25, 50],
    free_periods: [25],
    select_ability: :select_aroon_period,
    view_ability: :view_aroon,
    i18n_namespace: "assets.show.aroon",
    color_class_prefix: "aroon-color-dot--",
    teaser_key: "gates.aroon_teaser",
    upgrade_key: "gates.aroon_upgrade",
    paned: true,
    group: :trend
  ),
  stochastic_rsi: IndicatorConfig.new(
    kind: :stochastic_rsi,
    abbr: "StochRSI",
    builder: Indicators::StochasticRsiDataBuilderService,
    pro_periods: [9, 14, 21],
    free_periods: [14],
    select_ability: :select_stochastic_rsi_period,
    view_ability: :view_stochastic_rsi,
    i18n_namespace: "assets.show.stochastic_rsi",
    color_class_prefix: "stochastic_rsi-color-dot--",
    teaser_key: "gates.stochastic_rsi_teaser",
    upgrade_key: "gates.stochastic_rsi_upgrade",
    warmup_extra: 25,
    paned: true,
    group: :momentum
  ),
  supertrend: IndicatorConfig.new(
    kind: :supertrend,
    abbr: "ST",
    builder: Indicators::SupertrendDataBuilderService,
    pro_periods: nil,
    free_periods: nil,
    view_ability: :view_supertrend,
    i18n_namespace: "assets.show.supertrend",
    color_class_prefix: "supertrend-color-dot--",
    teaser_key: "gates.supertrend_teaser",
    upgrade_key: "gates.supertrend_upgrade",
    paned: false,
    group: :trend,
    params: { atr_period: 10, multiplier: 3.0 }
  ),
  donchian_channels: IndicatorConfig.new(
    kind: :donchian_channels,
    abbr: "DC",
    builder: Indicators::DonchianChannelsDataBuilderService,
    pro_periods: [10, 20, 55],
    free_periods: [20],
    select_ability: :select_donchian_channels_period,
    view_ability: :view_donchian_channels,
    i18n_namespace: "assets.show.donchian_channels",
    color_class_prefix: "donchian_channels-color-dot--",
    teaser_key: "gates.donchian_channels_teaser",
    upgrade_key: "gates.donchian_channels_upgrade",
    paned: false,
    group: :volatility
  ),
  cmf: IndicatorConfig.new(
    kind: :cmf,
    abbr: "CMF",
    builder: Indicators::CmfDataBuilderService,
    pro_periods: [10, 20, 21],
    free_periods: [20],
    select_ability: :select_cmf_period,
    view_ability: :view_cmf,
    i18n_namespace: "assets.show.cmf",
    color_class_prefix: "cmf-color-dot--",
    teaser_key: "gates.cmf_teaser",
    upgrade_key: "gates.cmf_upgrade",
    paned: true,
    group: :volume
  ),
  roc: IndicatorConfig.new(
    kind: :roc,
    abbr: "ROC",
    builder: Indicators::RocDataBuilderService,
    pro_periods: [9, 14, 25],
    free_periods: [14],
    select_ability: :select_roc_period,
    view_ability: :view_roc,
    i18n_namespace: "assets.show.roc",
    color_class_prefix: "roc-color-dot--",
    teaser_key: "gates.roc_teaser",
    upgrade_key: "gates.roc_upgrade",
    paned: true,
    group: :momentum
  ),
  awesome_oscillator: IndicatorConfig.new(
    kind: :awesome_oscillator,
    abbr: "AO",
    builder: Indicators::AwesomeOscillatorDataBuilderService,
    pro_periods: nil,
    free_periods: nil,
    view_ability: :view_awesome_oscillator,
    i18n_namespace: "assets.show.awesome_oscillator",
    color_class_prefix: "awesome_oscillator-color-dot--",
    teaser_key: "gates.awesome_oscillator_teaser",
    upgrade_key: "gates.awesome_oscillator_upgrade",
    warmup_extra: 33,
    paned: true,
    group: :momentum
  )
}.freeze
