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

    # The home page shows it, on a stock that people can look up.
    trait :charted do
      starts_on { Date.new(2026, 10, 21) }
      month_end_values { [100_000, 90_000, final_value.round] }
      holding_month_end_values { [100_000, 160_000, holding_value.round] }

      after(:build) do |result|
        symbol = result.example_symbol
        create(:stock, symbol: symbol, asset_values_count: 2) unless Asset.exists?(symbol: symbol)
      end
    end
  end
end
