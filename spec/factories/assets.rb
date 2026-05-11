# frozen_string_literal: true

FactoryBot.define do
  factory :asset do
    sequence(:symbol) { |n| "SYM#{n}" }
    sequence(:name)   { |n| "Company #{n}" }
    description { "#{name} (#{symbol})" }
    currency { "USD" }
    assetable { association :assets_stock }
  end

  # Bare assetable records (no shared columns — those live on Asset)
  factory :assets_stock, class: "Assets::Stock"
  factory :assets_crypto, class: "Assets::Crypto"
  factory :assets_index, class: "Assets::Index"
  factory :assets_foreign_exchange, class: "Assets::ForeignExchange" do
    base_currency  { "EUR" }
    quote_currency { "USD" }
  end
  factory :assets_commodity, class: "Assets::Commodity"
  factory :assets_interest_rate, class: "Assets::InterestRate"
  factory :assets_bond, class: "Assets::Bond"
  factory :assets_etf, class: "Assets::Etf"
end
