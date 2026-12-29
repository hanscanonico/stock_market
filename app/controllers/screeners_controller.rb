# frozen_string_literal: true

class ScreenersController < ApplicationController
  include ScreenerTracking
  include QuoteRequests

  MAX_RETURN_PATH = 1500 # as in Arena::BacktestsController, for JSON, which writes each "&" as six characters

  before_action -> { return_after_sign_in(return_page) }, unless: :user_signed_in?

  def index
    @screener = Screeners::IndexPage.build(params: screener_params, ability: current_ability, user: current_user)
    return show_ready_screens if !@screener.accessible? || @screener.nothing_asked?
    return unless @screener.submitted? && !@screener.empty_watchlist?

    if @screener.criteria.valid? && !screener_allowance.allows?(@screener.scan_fingerprint)
      @scan_limit_reached = true
    else
      show_results
    end
  end

  private

  # An email's link to a search leads there after signing in too.
  def return_page = request.fullpath.to_json.size <= MAX_RETURN_PATH ? request.fullpath : screeners_path

  def show_ready_screens
    @preview = Screeners::ReadyScreenPage.preview
    ask_as_the_page_opens { ask_for_list(@preview) }
  end

  def show_results
    @pagy, @results = pagy(@screener.matches)
    @scan = @screener.live_scan(@results)
    screener_allowance.spend(@screener.scan_fingerprint) if @screener.criteria.valid?
    ask_as_the_page_opens { ask_for_list(@scan) }
  end

  def screener_params
    params.permit(:sort, :saved_screener_id, *Screeners::IndexPage::CRITERIA)
  end
end
