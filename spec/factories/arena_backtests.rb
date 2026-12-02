# frozen_string_literal: true

FactoryBot.define do
  factory :arena_backtest, class: "Arena::Backtest" do
    user
    strategy_key { "momentum_5d" }
    horizon { "week" }
    config { { "top_n" => 2, "lookback" => 5, "frictionless" => false } }
    starts_on { Date.new(2025, 3, 3) }
    ends_on { Date.new(2025, 3, 28) }
    data_through { ends_on }
    sequence(:fingerprint) { |n| "fingerprint-#{n}" }
    status { "queued" }

    trait :succeeded do
      status { "succeeded" }
      finished_at { Time.current }
      final_value { 112_000 }
      total_return_pct { 12 }
      rounds_count { 3 }
      winning_rounds_count { 2 }
      best_round_pct { 6 }
      worst_round_pct { -1 }
      average_round_pct { 4 }
      fees_paid { 120 }
      equity { [["2025-03-03", 100_000.0], ["2025-03-28", 112_000.0]] }
    end
  end
end
