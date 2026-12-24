# frozen_string_literal: true

# A browser that shows our notifications to a user, as its push service knows it (ADR 0033).
class PushSubscription < ApplicationRecord
  # We send requests to the address a browser gives us, so it has to be a push service's.
  SERVICES = %w[fcm.googleapis.com jmt17.google.com updates.push.services.mozilla.com web.push.apple.com].freeze
  WINDOWS_SERVICES = ".notify.windows.com"
  MOST_PER_USER = 10
  # A phone switched off for longer has the email.
  KEPT_FOR = 12.hours
  TIMEOUTS = { open_timeout: 5, ssl_timeout: 5, read_timeout: 10 }.freeze

  belongs_to :user

  validates :endpoint, length: { maximum: 2000 }, uniqueness: true
  validates :p256dh, format: { with: /\A[\w-]{87}=?\z/ }
  validates :auth, format: { with: /\A[\w-]{22}={0,2}\z/ }
  validate :endpoint_of_a_push_service

  after_create :forget_the_oldest

  # +message+ is a hash with a title, a body and the path it opens.
  def deliver(message)
    WebPush.payload_send(endpoint: endpoint, p256dh: p256dh, auth: auth, message: message.to_json,
                         vapid: PushKeys.vapid, ttl: KEPT_FOR.to_i, urgency: "high", **TIMEOUTS)
  rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
    destroy!
  end

  private

  def endpoint_of_a_push_service
    uri = URI.parse(endpoint.to_s)
    known = SERVICES.include?(uri.host) || uri.host.to_s.end_with?(WINDOWS_SERVICES)
    errors.add(:endpoint, :invalid) unless uri.instance_of?(URI::HTTPS) && uri.port == 443 && uri.userinfo.nil? && known
  rescue URI::InvalidURIError
    errors.add(:endpoint, :invalid)
  end

  def forget_the_oldest
    user.push_subscriptions.order(id: :desc).offset(MOST_PER_USER).destroy_all
  end
end
