# frozen_string_literal: true

module Arena
  class PushUpcomingTradesJob < PushNewsJob
    queue_as :notifications

    private

    # +trades+ are those of FollowMailer.upcoming. An email that is late is queued again with this job, so a follow
    # keeps a mark of its own here.
    def message(user, trades)
      prices = trades.select { |trade| trade[:closes_at].future? }.index_by { |trade| trade[:follow_id] }
      follows = user.arena_follows.where(id: prices.keys).current
      untold = follows.select { |follow| follow.claim_notification!(prices[follow.id][:at].to_date) }
      AlertNotification.of_upcoming_trades(untold, prices)
    end
  end
end
