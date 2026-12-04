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
      @asset_values = @asset.asset_values.by_date_range(@start_date, @end_date)
      @asset_daily_change = @asset.daily_change_percent
      @asset_change_positive = @asset_daily_change && @asset_daily_change >= 0
    end
  end
end
