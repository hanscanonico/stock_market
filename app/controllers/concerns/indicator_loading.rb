# frozen_string_literal: true

module IndicatorLoading
  extend ActiveSupport::Concern

  private

  def gate_indicator(config)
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
    { access: access, allowed_periods: allowed_periods, periods: allowed_periods & requested }
  end

  def build_indicator_data(config, periods:, **)
    return { datasets: [], warmup_values: [] } if periods.empty? || @comparison_asset.present?

    warmup = load_warmup(periods, extra: config.warmup_extra)
    warmup = convert_warmup(warmup)
    datasets = config.builder.call(
      asset_values: @converted_asset_values,
      periods: periods,
      warmup_values: warmup
    )
    { datasets: datasets, warmup_values: warmup }
  end

  def load_warmup(periods, extra: 0)
    return [] unless @start_date

    @asset.asset_values
          .where(date: ...@start_date)
          .order(date: :desc)
          .limit(periods.max - 1 + extra)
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
