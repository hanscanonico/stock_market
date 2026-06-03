# frozen_string_literal: true

FactoryBot.define do
  factory :screener_usage do
    user
    scan_date { Date.current }
    fingerprint { SecureRandom.hex(32) }
  end
end
