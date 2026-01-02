# frozen_string_literal: true

FactoryBot.define do
  factory :stock do
    sequence(:symbol) { |n| "SYM#{n}" }
    sequence(:name) { |n| "Company #{n}" }
    description { "#{name} (#{symbol})" }
    category { "stock" }

    trait :sp500 do
      symbol { "^GSPC" }
      name { "S&P 500" }
      description { "S&P 500 Index - Market capitalization-weighted index of 500 large-cap stocks" }
      category { "index" }
    end

    trait :apple do
      symbol { "AAPL" }
      name { "Apple Inc." }
      description { "Apple Inc. (AAPL)" }
      category { "stock" }
    end

    trait :capgemini do
      symbol { "CAP.PA" }
      name { "Capgemini SE" }
      description { "Capgemini SE (CAP.PA)" }
      category { "stock" }
    end

    trait :index do
      category { "index" }
    end

    trait :crypto do
      category { "crypto" }
    end

    trait :foreign_exchange do
      category { "foreign_exchange" }
    end

    trait :commodity do
      category { "commodity" }
    end

    trait :interest_rate do
      category { "interest_rate" }
    end

    trait :bond do
      category { "bond" }
    end
  end
end
