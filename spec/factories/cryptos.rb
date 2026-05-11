# frozen_string_literal: true

FactoryBot.define do
  factory :crypto, class: "Asset" do
    sequence(:symbol) { |n| "CRYPTO#{n}" }
    sequence(:name)   { |n| "Crypto Asset #{n}" }
    description { "A cryptocurrency" }
    currency { "USD" }
    assetable { association :assets_crypto }
  end
end
