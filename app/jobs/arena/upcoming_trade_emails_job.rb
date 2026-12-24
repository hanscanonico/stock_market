# frozen_string_literal: true

module Arena
  # One email per user, with the followed strategies that would trade at a close coming soon.
  class UpcomingTradeEmailsJob < ApplicationJob
    queue_as :quotes

    def perform
      trades = UpcomingTradesService.call
      return if trades.empty?

      User.where(id: Follow.where(example_symbol: trades.keys.map(&:last)).select(:user_id))
          .find_each { |user| email(user, trades) }
    end

    private

    # If the email can't be queued, nothing was announced: the one of 12:00 UTC tells the trade.
    def email(user, trades)
      Follow.transaction do
        told = Follow.active_for(user).filter_map { |follow| announce(follow, trades) }
        FollowMailer.upcoming(user, told).deliver_later if told.any?
      end
    rescue StandardError => e
      Rails.logger.error("Arena::UpcomingTradeEmailsJob: user #{user.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { user_id: user.id }) if Sentry.initialized?
    end

    def announce(follow, trades)
      live = trades[follow.values_at(:example_key, :example_symbol)] or return
      return unless follow.announce!(live.date, after: live.asset.current_price_date)

      { follow_id: follow.id, price: live.price, at: live.local_time }
    end
  end
end
