# frozen_string_literal: true

FactoryBot.define do
  factory :stripe_event do
    sequence(:stripe_event_id) { |n| "evt_#{n}" }
    event_type { "invoice.payment_failed" }
    event_created_at { created_at || Time.current }
  end
end
