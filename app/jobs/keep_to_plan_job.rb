# frozen_string_literal: true

# For a member whose plan has just changed, and each day for everyone: a trial ends without a change to the account.
class KeepToPlanJob < ApplicationJob
  queue_as :notifications
  self.enqueue_after_transaction_commit = true

  def perform(user = nil)
    return keep(user) if user

    members.find_each { |member| keep_or_report(member) }
  end

  private

  def members
    [IndicatorAlert, PriceAlert, Arena::Agent].map { User.where(id: it.select(:user_id)) }.reduce(:or)
  end

  def keep(user)
    PlanMailer.pro_ended(user).deliver_later if Users::KeepToPlanService.call(user).any?
  end

  def keep_or_report(user)
    keep(user)
  rescue StandardError => e
    Rails.logger.error("KeepToPlanJob: user #{user.id} failed: #{e.message}")
    Sentry.capture_exception(e, extra: { user_id: user.id }) if Sentry.initialized?
  end
end
