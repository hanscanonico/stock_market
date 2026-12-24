# frozen_string_literal: true

class LiveQuotesController < ApplicationController
  include QuoteRequests

  # A page left open is no sign of its reader: its requests check that the session is still good, without extending it.
  prepend_before_action { request.env["devise.skip_trackable"] = true }
  before_action { head :not_found unless LiveQuotes::Board.enabled? }
  before_action(only: :alerts) { head :no_content unless user_signed_in? }

  def show
    asset = Asset.find_by!(symbol: params.expect(:symbol))
    LiveQuotes::WeekBoard.ask(asset.symbol) if params[:period] == "week"
    @live = LiveQuotes::InstrumentPrice.build(asset: asset, period: params[:period] == "week" ? :week : :day)
    ask_for_instrument(@live)
    answer_until(@live.next_update)
  end

  def markets
    @markets = LiveQuotes::Markets.build
    answer_with(@markets)
  end

  def list
    @list = asked_list(extended_hours: params[:extended_hours] != "false")
    answer_with(@list)
  end

  # The list above a member's alerts, with what their indicators become at those prices.
  def alerts
    @list = asked_list(extended_hours: false)
    @alerts = current_user.indicator_alerts.includes(:asset).where(id: params.expect(:alerts).split(","))
    @values_now = IndicatorAlerts::ValuesNow.build(alerts: @alerts, list: @list)
    answer_with(@list)
  end

  def indexes
    @now = LiveQuotes::IndexesNow.new(params.expect(:symbols).split(",").first(LiveQuotes::IndexesNow::MOST))
    answer_with(@now)
  end

  def current_markets
    @page = CurrentMarkets::IndexPage.build
    answer_with(@page.list)
  end

  # Without an answer the page keeps its figures and stops asking.
  def simulation
    @simulation = Investments::LiveSimulation.build(params.expect(:holdings))
    @simulation ? answer_with(@simulation.live_prices) : head(:no_content)
  end

  def movers
    @today = Movers::IndexPage.build.today
    ask_for_movers(@today)
    answer_until(@today.next_update)
  end

  private

  def asked_list(extended_hours:)
    symbols = params.expect(:symbols).split(",").first(LiveQuotes::PriceList::MOST)
    LiveQuotes::PriceList.new(Asset.where(symbol: symbols), extended_hours: extended_hours)
  end

  def answer_with(list)
    ask_for_list(list)
    answer_until(list.next_update)
  end
end
