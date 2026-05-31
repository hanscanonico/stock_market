# frozen_string_literal: true

FactoryBot.define do
  factory :indicator_alert do
    association :user
    association :asset, factory: :stock

    indicator_kind { "rsi" }
    period         { 14 }
    output         { "value" }
    comparator     { "crosses_above" }
    threshold      { 70.0 }
    active         { true }
    repeat         { true }
    cooldown_hours { 24 }
    params         { {} }

    trait :series_comparison do
      threshold    { nil }
      compare_kind { "sma" }
      compare_period { 50 }
      compare_output { "value" }
    end

    trait :inactive do
      active { false }
    end

    trait :one_shot do
      repeat { false }
    end

    trait :macd do
      indicator_kind { "macd" }
      period         { nil }
      output         { "macd" }
    end
  end
end
