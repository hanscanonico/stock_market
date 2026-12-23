# frozen_string_literal: true

class LiveQuotesController < ApplicationController
  before_action { head :not_found unless LiveQuotes::Board.enabled? }

  def show
    @live = LiveQuotes::InstrumentPrice.build(asset: Asset.find_by!(symbol: params.expect(:symbol)))
    LiveQuotes::Board.ask_for([@live.asset.symbol]) if @live.stale?
    answer_until(@live.next_update)
  end

  def markets
    @markets = LiveQuotes::Markets.build
    LiveQuotes::Board.ask_for(@markets.stale_symbols)
    answer_until(@markets.next_update)
  end

  private

  def answer_until(seconds)
    response.headers["X-Next-Update"] = seconds.to_s
    response.headers["X-Robots-Tag"] = "noindex"
  end
end
