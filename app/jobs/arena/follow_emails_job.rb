# frozen_string_literal: true

module Arena
  # One email per user, with the followed strategies whose position changed since the last one, and one with
  # those announced before a close that decided otherwise.
  class FollowEmailsJob < ApplicationJob
    queue_as :notifications

    def perform
      User.where(id: Follow.select(:user_id)).find_each { |user| email(user) }
    end

    private

    def email(user)
      active = Follow.active_for(user)
      news = user.arena_follows.group_by(&:claim_news!).transform_values { |follows| (follows & active).map(&:id) }
      FollowMailer.moves(user, news[:moved]).deliver_later if news[:moved].present?
      FollowMailer.called_off(user, news[:called_off]).deliver_later if news[:called_off].present?
    rescue StandardError => e
      Rails.logger.error("Arena::FollowEmailsJob: user #{user.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { user_id: user.id }) if Sentry.initialized?
    end
  end
end
