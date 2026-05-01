# frozen_string_literal: true

module EmaLoading
  extend ActiveSupport::Concern

  private

  def gate_ema
    if can?(:select_ema_period, :asset)
      @ema_allowed_periods = [20, 50, 100, 200]
      @ema_access = :pro
    elsif can?(:view_ema, :asset)
      @ema_allowed_periods = [50]
      @ema_access = :free
    else
      @ema_allowed_periods = []
      @ema_access = :none
    end

    requested = Array(show_params[:ema_periods]).map(&:to_i).select(&:positive?)
    @ema_periods = @ema_allowed_periods & requested
  end

  def load_ema_warmup
    @ema_warmup_values = []
    return unless @start_date

    @ema_warmup_values = @asset.asset_values
                               .where(date: ...@start_date)
                               .order(date: :desc)
                               .limit(@ema_periods.max - 1)
                               .reverse
  end

  def build_ema_data
    @ema_datasets = []
    @ema_warmup_values = []
    return if @ema_periods.empty? || @comparison_asset.present?

    load_ema_warmup
    convert_ema_warmup
    @ema_datasets = EmaDataBuilder.call(
      asset_values: @converted_asset_values,
      periods: @ema_periods,
      warmup_values: @ema_warmup_values
    )
  end

  def convert_ema_warmup
    return if @ema_warmup_values.empty?

    target = @display_currency || @asset.currency
    return if target == @asset.currency

    @ema_warmup_values = CurrencyConverter.call(
      asset_values: @ema_warmup_values,
      source_currency: @asset.currency,
      target_currency: target,
      start_date: @ema_warmup_values.first.date,
      end_date: @ema_warmup_values.last.date
    )
  end
end
