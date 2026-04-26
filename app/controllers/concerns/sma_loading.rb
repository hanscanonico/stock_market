# frozen_string_literal: true

module SmaLoading
  extend ActiveSupport::Concern

  private

  def gate_sma
    if can?(:select_sma_period, :asset)
      @sma_allowed_periods = [20, 50, 100, 200]
      @sma_access = :pro
    elsif can?(:view_sma, :asset)
      @sma_allowed_periods = [50]
      @sma_access = :free
    else
      @sma_allowed_periods = []
      @sma_access = :none
    end

    requested = Array(show_params[:sma_periods]).map(&:to_i).select(&:positive?)
    @sma_periods = @sma_allowed_periods & requested
  end

  def load_sma_warmup
    @sma_warmup_values = []
    return unless @start_date

    @sma_warmup_values = @asset.asset_values
                               .where(date: ...@start_date)
                               .order(date: :desc)
                               .limit(@sma_periods.max - 1)
                               .reverse
  end

  def build_sma_data
    @sma_datasets = []
    @sma_warmup_values = []
    return if @sma_periods.empty? || @comparison_asset.present?

    load_sma_warmup
    convert_sma_warmup
    @sma_datasets = SmaDataBuilder.call(
      asset_values: @converted_asset_values,
      periods: @sma_periods,
      warmup_values: @sma_warmup_values
    )
  end

  def convert_sma_warmup
    return if @sma_warmup_values.empty?

    target = @display_currency || @asset.currency
    return if target == @asset.currency

    @sma_warmup_values = CurrencyConverter.call(
      asset_values: @sma_warmup_values,
      source_currency: @asset.currency,
      target_currency: target,
      start_date: @sma_warmup_values.first.date,
      end_date: @sma_warmup_values.last.date
    )
  end
end
