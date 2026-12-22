# frozen_string_literal: true

class ScreenersController < ApplicationController
  include ScreenerTracking

  def index
    @screener = Screeners::IndexPage.build(params: screener_params, ability: current_ability, user: current_user)

    return unless @screener.submitted? && @screener.accessible? && !@screener.empty_watchlist?

    if @screener.criteria.valid? && !screener_scan_allowed?(@screener.scan_fingerprint)
      @scan_limit_reached = true
    else
      @pagy, @results = pagy(@screener.matches)
      record_screener_scan(@screener.scan_fingerprint) if @screener.criteria.valid?
    end
  end

  private

  def screener_params
    params.permit(:category, :sort, :indicator_kind, :period, :output,
                  :comparator, :threshold, :compare_kind, :compare_period,
                  :compare_output, :saved_screener_id, params: {})
  end
end
