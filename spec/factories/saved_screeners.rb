# frozen_string_literal: true

FactoryBot.define do
  factory :saved_screener do
    association :user
    name       { "Oversold large caps" }
    category   { "all" }
    indicator_kind { "rsi" }
    period     { 14 }
    output     { "value" }
    comparator { "is_below" }
    threshold  { 30.0 }
    active     { true }
    params     { {} }

    # notify survives validation only for Pro owners — the model clamps it
    # to false on free plans.
    trait :notifying do
      association :user, factory: %i[user pro]
      notify { true }
    end

    trait :muted do
      notify { false }
    end

    trait :inactive do
      active { false }
    end

    trait :series_comparison do
      threshold      { nil }
      compare_kind   { "sma" }
      compare_period { 50 }
      compare_output { "value" }
    end
  end
end
