# frozen_string_literal: true

# Tells a user's devices what an email also tells them (ADR 0033). Each kind of news writes its +message+.
class PushNewsJob < ApplicationJob
  queue_as :notifications

  def perform(user, *, **)
    devices = user.push_subscriptions.reachable.to_a
    return if devices.empty?

    message = I18n.with_locale(user.locale) { message(user, *, **) }
    ActiveJob.perform_all_later(devices.map { |device| PushNotificationJob.new(device, message) }) if message
  end
end
