# frozen_string_literal: true

FactoryBot.define do
  factory :arena_stop_loss_result, class: "Arena::StopLossResult" do
    example_key { "golden_cross" }
    example_symbol { "SPY" }
    stop_loss { nil }
    starts_on { Date.new(2016, 12, 21) }
    data_through { Date.new(2026, 12, 21) }
    final_value { 200_000 }
    max_drawdown_pct { -30 }
  end
end
