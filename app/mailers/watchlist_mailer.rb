# frozen_string_literal: true

class WatchlistMailer < ApplicationMailer
  helper :application, :instrument_prices, :live_quotes, :watchlists

  # +moves+ are hashes of an asset's id, its price, its change since the last close and the time of that price.
  def moves(user, moves)
    @moves = WatchlistItem.moves_to_tell(user, moves)
    return if @moves.empty?

    @percent = user.watchlist_move_percent

    recurring_mail("watchlist_moves", user, subject: ApplicationController.helpers.watchlist_moves_subject(@moves))
  end
end
