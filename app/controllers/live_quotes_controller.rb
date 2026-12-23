# frozen_string_literal: true

class LiveQuotesController < ApplicationController
  before_action { head :not_found unless LiveQuotes::Board.enabled? }

  def show
    @live = LiveQuotes::InstrumentPrice.build(asset: Asset.find_by!(symbol: params.expect(:symbol)))
    LiveQuotes::Board.ask_for([@live.asset.symbol]) if @live.stale?
    response.headers["X-Next-Update"] = @live.next_update.to_s
    response.headers["X-Robots-Tag"] = "noindex"
  end
end
