# frozen_string_literal: true

FactoryBot.define do
  factory :arena_stock_result, class: "Arena::StockResult" do
    example_key { "golden_cross" }
    example_symbol { "KO" }
    starts_on { Date.new(2016, 12, 21) }
    data_through { Date.new(2026, 12, 21) }
    final_value { 150_000 }
    max_drawdown_pct { -20 }
    days_invested_pct { 60 }
    closed_trades_count { 10 }
    winning_trades_count { 4 }
    holding_value { 200_000 }
    holding_max_drawdown_pct { -30 }
  end
end
