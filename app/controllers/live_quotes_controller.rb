# frozen_string_literal: true

class LiveQuotesController < ApplicationController
  before_action { head :not_found unless LiveQuotes::Board.enabled? }

  def show
    asset = Asset.find_by!(symbol: params.expect(:symbol))
    LiveQuotes::WeekBoard.ask(asset.symbol) if params[:period] == "week"
    @live = LiveQuotes::InstrumentPrice.build(asset: asset, period: params[:period] == "week" ? :week : :day)
    LiveQuotes::Board.ask_for([asset.symbol], day: true) if @live.stale? || @live.undrawn?
    answer_until(@live.next_update)
  end

  def markets
    @markets = LiveQuotes::Markets.build
    answer_with(@markets)
  end

  def list
    symbols = params.expect(:symbols).split(",").first(LiveQuotes::PriceList::MOST)
    @list = LiveQuotes::PriceList.new(Asset.where(symbol: symbols))
    answer_with(@list)
  end

  def movers
    @today = Movers::IndexPage.build.today
    LiveQuotes::MoversBoard.ask if @today.stale?
    answer_until(@today.next_update)
  end

  private

  def answer_with(list)
    LiveQuotes::Board.ask_for(list.stale_symbols)
    answer_until(list.next_update)
  end

  def answer_until(seconds)
    response.headers["X-Next-Update"] = seconds.to_s
    response.headers["X-Robots-Tag"] = "noindex"
  end
end
