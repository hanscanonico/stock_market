# frozen_string_literal: true

FactoryBot.define do
  factory :etf, class: "Asset" do
    sequence(:symbol) { |n| "ETF#{n}" }
    sequence(:name)   { |n| "ETF Fund #{n}" }
    description { "An ETF" }
    currency { "USD" }
    assetable { association :assets_etf }
  end
end
