# frozen_string_literal: true

# A browser that shows our notifications to a user, as its push service knows it (ADR 0033).
class PushSubscription < ApplicationRecord
  # We send requests to the address a browser gives us, so it has to be a push service's.
  ADDRESS = %r{\Ahttps://(?:fcm\.googleapis\.com|jmt17\.google\.com|updates\.push\.services\.mozilla\.com|
                           (?:[\w-]+\.)+push\.apple\.com|(?:[\w-]+\.)+notify\.windows\.com)
               /(?:[\w./:?=&+~-]|%\h\h)*\z}x
  MOST_PER_USER = 10
  # A phone switched off for longer has the email.
  KEPT_FOR = 12.hours
  TIMEOUTS = { open_timeout: 5, ssl_timeout: 5, read_timeout: 10 }.freeze

  belongs_to :user

  # The one of ours that the browser was given: it takes no message signed with another.
  attribute :server_key, default: -> { PushKeys.public_key }
  scope :reachable, -> { where(server_key: PushKeys.public_key) }

  validates :endpoint, format: { with: ADDRESS }, length: { maximum: 2000 }, uniqueness: true
  validates :p256dh, format: { with: /\A[\w-]{87}=?\z/ }
  validates :auth, format: { with: /\A[\w-]{22}={0,2}\z/ }
  validate :keys_that_encrypt

  after_create :forget_the_oldest

  # +message+ is a hash with a title, a body, the path it opens, and +before+ if it is worthless after that time.
  def deliver(message)
    kept_for = [KEPT_FOR, (message[:before] - Time.current if message[:before])].compact.min.to_i
    return unless kept_for.positive?

    WebPush.payload_send(endpoint: endpoint, p256dh: p256dh, auth: auth, message: message.except(:before).to_json,
                         vapid: PushKeys.vapid, ttl: kept_for, urgency: "high", **TIMEOUTS)
  rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
    destroy!
  end

  private

  # Any that don't would make every notification to this device fail.
  def keys_that_encrypt
    WebPush::Encryption.encrypt("{}", p256dh.to_s, auth.to_s)
  rescue ArgumentError, OpenSSL::OpenSSLError
    errors.add(:base, :invalid)
  end

  def forget_the_oldest
    user.push_subscriptions.order(id: :desc).offset(MOST_PER_USER).destroy_all
  end
end
