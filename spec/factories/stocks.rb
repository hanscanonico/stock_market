# frozen_string_literal: true

FactoryBot.define do
  factory :stock, class: "Asset" do
    sequence(:symbol) { |n| "SYM#{n}" }
    sequence(:name)   { |n| "Company #{n}" }
    description { "#{name} (#{symbol})" }
    currency { "USD" }
    assetable { association :assets_stock }

    trait :sp500 do
      symbol { "^GSPC" }
      name { "S&P 500" }
      description { "S&P 500 Index - Market capitalization-weighted index of 500 large-cap stocks" }
    end

    trait :apple do
      symbol { "AAPL" }
      name { "Apple Inc." }
      description { "Apple Inc. (AAPL)" }
    end

    trait :capgemini do
      symbol { "CAP.PA" }
      name { "Capgemini SE" }
      description { "Capgemini SE (CAP.PA)" }
    end
  end
end
