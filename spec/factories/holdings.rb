# frozen_string_literal: true

FactoryBot.define do
  factory :holding do
    association :user
    association :asset, factory: :stock
    shares { 10 }
    average_price { 100.0 }
    currency { "USD" }

    trait :crypto do
      association :asset, factory: :crypto
      currency { "USD" }
    end
  end
end
