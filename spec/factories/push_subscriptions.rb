# frozen_string_literal: true

FactoryBot.define do
  factory :push_subscription do
    user
    sequence(:endpoint) { |n| "https://fcm.googleapis.com/fcm/send/device-#{n}" }
    p256dh { WebPush.generate_key.public_key.delete("=") }
    auth { Base64.urlsafe_encode64(Random.bytes(16), padding: false) }
  end
end
