# frozen_string_literal: true

class RefreshMarketMoversJob < RefreshLiveQuotesJob
  REQUESTS = PriceSources::YahooMarketMoversService::RANKINGS.size

  queue_as :quotes

  def perform
    return if LiveQuotes::Board.paused? || !Array.new(REQUESTS) { LiveQuotes::Board.request_allowed?(list: true) }.all?

    LiveQuotes::MoversBoard.write(PriceSources::YahooMarketMoversService.call)
  end
end
