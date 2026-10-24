# frozen_string_literal: true

FactoryBot.define do
  factory :stock_value, class: "Assets::Value" do
    association :asset, factory: :stock
    sequence(:date) { |n| Date.current - n.days }

    transient do
      base_price { 100.0 }
    end

    open { base_price }
    close { base_price }
    low { [open, close].min - 5.0 }
    high { [open, close].max + 5.0 }
    volume { Faker::Number.between(from: 1000, to: 1_000_000) }
    dividends { 0.0 }
    stock_splits { 0.0 }

    # Widens low/high around an explicitly given open/close so OHLC validations always pass.
    after(:build) do |asset_value, _evaluator|
      min_price = [asset_value.open, asset_value.close].compact.min || 100.0
      max_price = [asset_value.open, asset_value.close].compact.max || 100.0

      asset_value.low = [asset_value.low, min_price].min if asset_value.low && asset_value.low > min_price

      asset_value.high = [asset_value.high, max_price].max if asset_value.high && asset_value.high < max_price
    end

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
