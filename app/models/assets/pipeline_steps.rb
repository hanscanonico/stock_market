# frozen_string_literal: true

module Assets
  module PipelineSteps
    private

    def parse_date(date_string)
      return nil if date_string.blank?

      Date.parse(date_string)
    rescue ArgumentError
      nil
    end

    def load_asset_data
      @asset = Asset.find_by_symbol!(CGI.unescape(@params[:symbol].to_s))
      @start_date = parse_date(@params[:start_date])
      @end_date = parse_date(@params[:end_date])
      @assets = Asset.where.not(id: @asset.id).order(:name)
      @asset_values = @asset.asset_values.by_date_range(@start_date, @end_date)
      @asset_daily_change = @asset.daily_change_percent
      @asset_change_positive = @asset_daily_change && @asset_daily_change >= 0
    end

    def gate_history
      return if @ability.can?(:view_full_history, :asset)

      min_start = 1.year.ago.to_date
      @start_date = [@start_date, min_start].max if @start_date
      @start_date ||= min_start
      @history_limited = true
    end

    def gate_comparison
      return unless @params[:compare_with].present? && @ability.cannot?(:compare_chart, :asset)

      @comparison_locked = true
      @compare_with_blocked = true
    end

    def gate_currency
      return if @ability.can?(:select_currency, :asset)

      @display_currency = nil
    end
  end
end
