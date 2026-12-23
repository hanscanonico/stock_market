# frozen_string_literal: true

FactoryBot.define do
  factory :arena_stop_loss_result, class: "Arena::StopLossResult" do
    example_key { "golden_cross" }
    example_symbol { "SPY" }
    stop_loss { nil }
    trailing_stop { nil }
    starts_on { Date.new(2016, 12, 21) }
    data_through { Date.new(2026, 12, 21) }
    final_value { 200_000 }
    max_drawdown_pct { -30 }

    # The same test with each limit too.
    trait :with_limits do
      after(:create) do |plain|
        Arena::StopLossResult::LIMITS.each { |limit| Arena::StopLossResult.create!(plain.attributes.except("id").merge([limit].to_h)) }
      end
    end
  end
end
