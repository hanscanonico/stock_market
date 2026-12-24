# frozen_string_literal: true

class WatchlistMailer < ApplicationMailer
  helper :application, :instrument_prices, :live_quotes, :watchlists

  # +moves+ are hashes of an asset's id, its price, its change since the last close and the time of that price.
  def moves(user, moves)
    assets = user.watchlist_items.where(asset_id: moves.pluck(:asset_id)).includes(:asset).map(&:asset).index_by(&:id)
    @moves = moves.filter_map { |move| move.merge(asset: assets[move[:asset_id]]) if assets[move[:asset_id]] }
    @percent = user.watchlist_move_percent
    return if @moves.empty? || @percent.nil?

    recurring_mail("watchlist_moves", user, subject: ApplicationController.helpers.watchlist_moves_subject(@moves))
  end
end
