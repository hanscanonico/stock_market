# frozen_string_literal: true

class PushWatchlistMovesJob < PushNewsJob
  queue_as :notifications

  private

  # +moves+ are those of WatchlistMailer.moves.
  def message(user, moves) = AlertNotification.of_moves(WatchlistItem.moves_to_tell(user, moves))
end
