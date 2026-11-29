# frozen_string_literal: true

module IndicatorLoading
  extend ActiveSupport::Concern
  include CachedRead

  private

  def indicator_selection(config)
    return parameterless_indicator_selection(config) if config.period_free?

    requested = Array(show_params["#{config.kind}_periods"]).map(&:to_i).select(&:positive?)
    { periods: config.periods & requested, resolved_params: {} }
  end

  def parameterless_indicator_selection(config)
    return { periods: [], resolved_params: {} } unless show_params["#{config.kind}_enabled"] == "1"

    { periods: nil, resolved_params: config.resolve_params(show_params["#{config.kind}_params"]) }
  end

  def build_indicator_data(config, periods:, resolved_params: {})
    return { datasets: [], warmup_values: [] } if periods&.empty? || @comparison_asset.present?

    warmup = load_warmup(periods, extra: config.warmup_rows(period: periods&.max, params: resolved_params))
    warmup = convert_warmup(warmup)

    # The key must cover everything the converted series and warmup derive from; warmup_values stays
    # uncached (cheap, and callers read it directly).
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
          .before(@start_date)
          .recent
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
