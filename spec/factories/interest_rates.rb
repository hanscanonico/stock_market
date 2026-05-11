# frozen_string_literal: true

FactoryBot.define do
  factory :interest_rate, class: "Asset" do
    sequence(:symbol) { |n| "RATE#{n}" }
    sequence(:name)   { |n| "Interest Rate #{n}" }
    description { "An interest rate" }
    currency { "USD" }
    assetable { association :assets_interest_rate }
  end
end
