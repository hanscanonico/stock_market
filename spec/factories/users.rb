# frozen_string_literal: true

FactoryBot.define do
  factory :user do
    email { Faker::Internet.email }
    password { "password123" }
    confirmed_at { Time.current }

    trait :unconfirmed do
      confirmed_at { nil }
    end

    trait :pro do
      plan { "pro" }
    end

    trait :on_pro_trial do
      pro_trial_ends_at { 3.days.from_now }
    end

    trait :with_stripe do
      stripe_customer_id { "cus_#{SecureRandom.hex(8)}" }
      stripe_subscription_id { "sub_#{SecureRandom.hex(8)}" }
      subscription_status { "active" }
      plan { "pro" }
    end
  end
end
