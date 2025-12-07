# frozen_string_literal: true

FactoryBot.define do
  factory :stock_value do
    association :stock
    # Use sequence to ensure unique dates per factory creation
    sequence(:date) { |n| Date.current - n.days }
    open { Faker::Number.decimal(l_digits: 3, r_digits: 2) }
    high { open + Faker::Number.decimal(l_digits: 1, r_digits: 2) }
    low { [open - Faker::Number.decimal(l_digits: 1, r_digits: 2), 0.01].max }
    close { Faker::Number.between(from: low, to: high) }
    volume { Faker::Number.between(from: 1000, to: 1_000_000) }
    dividends { 0.0 }
    stock_splits { 0.0 }

    trait :with_dividends do
      dividends { Faker::Number.decimal(l_digits: 1, r_digits: 3) }
    end

    trait :with_stock_split do
      stock_splits { 2.0 }
    end

    trait :today do
      date { Date.current }
    end

    trait :yesterday do
      date { 1.day.ago }
    end

    trait :last_week do
      date { 1.week.ago }
    end
  end
end
