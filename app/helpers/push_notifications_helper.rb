# frozen_string_literal: true

module PushNotificationsHelper
  def push_notifications_attributes
    { hidden: true, aria: { live: "polite" },
      data: { controller: "push-notifications", push_notifications_worker_value: service_worker_path(format: :js),
              push_notifications_key_value: PushKeys.public_key,
              push_notifications_endpoints_value: current_user.push_subscriptions.reachable.pluck(:endpoint) } }
  end
end
