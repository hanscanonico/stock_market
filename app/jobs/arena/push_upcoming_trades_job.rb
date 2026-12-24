# frozen_string_literal: true

module Arena
  class PushUpcomingTradesJob < PushNewsJob
    queue_as :notifications

    private

    # +trades+ are those of FollowMailer.upcoming, which may have left first: its mark on a follow doesn't count here.
    def message(user, trades)
      prices = trades.select { |trade| trade[:closes_at].future? }.index_by { |trade| trade[:follow_id] }
      AlertNotification.of_upcoming_trades(user.arena_follows.where(id: prices.keys).current, prices)
    end
  end
end
