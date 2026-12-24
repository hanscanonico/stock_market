# frozen_string_literal: true

class RefreshWeekPricesJob < RefreshLiveQuotesJob
  queue_as :quotes

  def perform(symbol)
    return if LiveQuotes::Board.paused? || !LiveQuotes::Board.request_allowed?

    LiveQuotes::WeekBoard.write(PriceSources::YahooWeekPricesService.call(symbol: symbol))
  end
end
