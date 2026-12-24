# frozen_string_literal: true

module Arena
  # One email and one notification per user, with the followed strategies that would trade at a close coming soon.
  class UpcomingTradeEmailsJob < ApplicationJob
    queue_as :quotes

    def perform
      trades = UpcomingTradesService.call
      return if trades.empty?

      User.where(id: Follow.where(example_symbol: trades.keys.map(&:last)).select(:user_id))
          .find_each { |user| email(user, trades) }
    end

    private

    def email(user, trades)
      untold = Follow.active_for(user).filter_map { |follow| trade_of(follow, trades) }
      return if untold.empty?

      FollowMailer.upcoming(user, untold).deliver_later
      PushUpcomingTradesJob.perform_later(user, untold)
    rescue StandardError => e
      Rails.logger.error("Arena::UpcomingTradeEmailsJob: user #{user.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { user_id: user.id }) if Sentry.initialized?
    end

    def trade_of(follow, trades)
      live = trades[follow.values_at(:example_key, :example_symbol)]
      return unless live && follow.unannounced?(live.date, after: live.asset.current_price_date)

      { follow_id: follow.id, price: live.price, at: live.local_time, closes_at: live.closes_at }
    end
  end
end
