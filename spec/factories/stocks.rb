# frozen_string_literal: true

FactoryBot.define do
  factory :stock do
    sequence(:symbol) { |n| "SYM#{n}" }
    sequence(:name) { |n| "Company #{n}" }
    index { "NASDAQ" }
    description { "#{name} (#{symbol}) - #{index}" }

    trait :sp500 do
      symbol { "^GSPC" }
      name { "S&P 500" }
      index { "S&P 500" }
      description { "S&P 500 Index - Market capitalization-weighted index of 500 large-cap stocks" }
    end

    trait :apple do
      symbol { "AAPL" }
      name { "Apple Inc." }
      index { "NASDAQ" }
      description { "Apple Inc. (AAPL) - NASDAQ" }
    end

    trait :capgemini do
      symbol { "CAP.PA" }
      name { "Capgemini SE" }
      index { "Euronext Paris" }
      description { "Capgemini SE (CAP.PA) - Euronext Paris" }
    end
  end
end
