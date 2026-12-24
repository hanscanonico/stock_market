# frozen_string_literal: true

class CheckWatchlistMovesJob < ApplicationJob
  queue_as :quotes
  limits_concurrency key: "watchlist_moves", duration: 5.minutes

  def perform
    Watchlists::BigMovesService.call.group_by { |item, _live| item.user }.each { |user, moves| announce(user, moves) }
  end

  private

  # Marked afterwards: a run that dies in between sends the email twice rather than never.
  def announce(user, moves)
    told = moves.map do |item, live|
      { asset_id: item.asset_id, price: live.price, change: live.change, at: live.local_time }
    end
    WatchlistMailer.moves(user, told).deliver_later
    PushWatchlistMovesJob.perform_later(user, told)
    moves.each { |item, live| item.update_columns(moved_on: live.date, updated_at: Time.current) }
  end
end
