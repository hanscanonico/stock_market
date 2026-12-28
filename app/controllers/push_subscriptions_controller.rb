# frozen_string_literal: true

class PushSubscriptionsController < ApplicationController
  before_action :authenticate_user!

  def create
    device = current_user.push_subscriptions.build(params.expect(push_subscription: %i[endpoint p256dh auth]))
    if device.save
      PushNotificationJob.perform_later(device, first_notification)
      redirect_back_or_to indicator_alerts_path, notice: t("push_notifications.turned_on"), status: :see_other
    else
      redirect_back_or_to indicator_alerts_path, alert: t("push_notifications.failed"), status: :see_other
    end
  end

  def destroy
    current_user.push_subscriptions.where(endpoint: params.expect(:endpoint)).destroy_all
    redirect_back_or_to indicator_alerts_path, notice: t("push_notifications.turned_off"), status: :see_other
  end

  private

  # Shows at once that they arrive.
  def first_notification
    { title: t("push_notifications.first.title"), body: t("push_notifications.first.body"),
      path: indicator_alerts_path(member: true) }
  end
end
