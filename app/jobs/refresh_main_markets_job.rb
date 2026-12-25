# frozen_string_literal: true

# Most visits are the first in half an hour. Theirs, and the pages crawlers get, open on these prices all the same.
class RefreshMainMarketsJob < ApplicationJob
  queue_as :quotes

  def perform
    return unless LiveQuotes::Board.enabled?

    markets = LiveQuotes::Markets.of_every_language
    LiveQuotes::Board.ask_for(markets.stale_symbols, day: markets.undrawn?)
  end
end
