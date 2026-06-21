# frozen_string_literal: true

module IndicatorLoading
  extend ActiveSupport::Concern
  include CachedRead

  private

  def gate_indicator(config)
    return gate_parameterless_indicator(config) if config.period_free?

    if can?(config.select_ability, :asset)
      allowed_periods = config.pro_periods
      access = :pro
    elsif can?(config.view_ability, :asset)
      allowed_periods = config.free_periods
      access = :free
    else
      allowed_periods = []
      access = :none
    end
    requested = Array(show_params["#{config.kind}_periods"]).map(&:to_i).select(&:positive?)
    { access: access, allowed_periods: allowed_periods, periods: allowed_periods & requested,
      period_free: false, resolved_params: {} }
  end

  def gate_parameterless_indicator(config)
    base = { allowed_periods: nil, period_free: true }
    return base.merge(access: :none, periods: [], resolved_params: {}) unless can?(config.view_ability, :asset)

    unless show_params["#{config.kind}_enabled"] == "1"
      return base.merge(access: :free, periods: [],
                        resolved_params: {})
    end

    resolved_params = resolve_indicator_params(config)
    base.merge(access: :free, periods: nil, resolved_params: resolved_params)
  end

  def resolve_indicator_params(config)
    return {} if config.params.empty?

    submitted = show_params["#{config.kind}_params"].to_h
    config.params.each_with_object({}) do |(key, default), out|
      val = submitted[key.to_s]
      out[key] = if val.present?
                   default.is_a?(Integer) ? val.to_i : val.to_f
                 else
                   default
                 end
    end
  end

  def build_indicator_data(config, periods:, resolved_params: {}, **)
    return { datasets: [], warmup_values: [] } if periods&.empty? || @comparison_asset.present?

    warmup = load_warmup(periods, extra: config.warmup_extra(resolved_params))
    warmup = convert_warmup(warmup)

    # The indicator math (config.builder) is the expensive part and is fully
    # determined by the converted series + warmup, which in turn derive from the
    # discriminators below. warmup_values is recomputed each time (cheap query)
    # since callers read it directly; only the datasets are cached.
    datasets = cache_read("indicator/datasets", @asset.cache_fingerprint, config.kind,
                          @start_date, @end_date, @display_currency || @asset.currency,
                          Array(periods).sort, resolved_params) do
      builder_args = { asset_values: @converted_asset_values, warmup_values: warmup }
      builder_args[:periods] = periods unless periods.nil?
      builder_args[:params] = resolved_params if resolved_params.any?
      config.builder.call(**builder_args)
    end

    { datasets: datasets, warmup_values: warmup }
  end

  def load_warmup(periods, extra: 0)
    return [] unless @start_date

    limit = periods.nil? ? extra : (periods.max - 1 + extra)
    return [] if limit <= 0

    @asset.asset_values
          .where(date: ...@start_date)
          .order(date: :desc)
          .limit(limit)
          .reverse
  end

  def convert_warmup(warmup)
    return warmup if warmup.empty?

    target = @display_currency || @asset.currency
    return warmup if target == @asset.currency

    Currencies::ConverterService.call(
      asset_values: warmup,
      source_currency: @asset.currency,
      target_currency: target,
      start_date: warmup.first.date,
      end_date: warmup.last.date
    )
  end
end
