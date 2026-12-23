# frozen_string_literal: true

module Arena
  # One email per user, with the followed strategies whose position changed since the last one.
  class FollowEmailsJob < ApplicationJob
    queue_as :notifications

    def perform
      User.where(id: Follow.select(:user_id)).find_each { |user| email(user) }
    end

    private

    def email(user)
      active = Follow.active_for(user)
      moved = user.arena_follows.select(&:claim_move!) & active
      FollowMailer.moves(user, moved.map(&:id)).deliver_later if moved.any?
    rescue StandardError => e
      Rails.logger.error("Arena::FollowEmailsJob: user #{user.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { user_id: user.id }) if Sentry.initialized?
    end
  end
end
