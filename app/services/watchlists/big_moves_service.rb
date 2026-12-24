# frozen_string_literal: true

module Watchlists
  # { watchlist item => LiveQuotes::InstrumentPrice }, for the big moves its user hasn't heard about (ADR 0031).
  class BigMovesService
    include Callable

    def call
      items = WatchlistItem.with_move_emails.includes(:asset, :user).order(:id).to_a
      prices = LiveQuotes::NewestPricesService.call(items.map(&:asset).uniq)
      items.index_with { |item| prices.fetch(item.asset_id) }.select { |item, live| item.big_move?(live) }
    end
  end
end
