# frozen_string_literal: true

FactoryBot.define do
  factory :foreign_exchange, class: "Asset" do
    transient do
      base_currency  { "EUR" }
      quote_currency { "USD" }
    end

    sequence(:symbol) { |n| "FX#{n}" }
    sequence(:name)   { |n| "Foreign Exchange #{n}" }
    description { "A foreign exchange" }
    currency { "USD" }

    assetable do
      association :assets_foreign_exchange,
                  base_currency: base_currency,
                  quote_currency: quote_currency
    end
  end
end
