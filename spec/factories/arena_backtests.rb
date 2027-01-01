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
      benchmark_symbol { "SPY" if benchmark.any? || benchmark_return_pct }
    end

    # A user's own rules, tested in ten seconds: buy under an RSI of 30, sell above 90.
    trait :own_rules do
      succeeded
      strategy_key { "custom_rules" }
      horizon { "continuous" }
      ends_on { Date.new(2025, 4, 30) }
      started_at { finished_at - 10 }
      config do
        rule = { "indicator_kind" => "rsi", "period" => 14, "output" => "value" }
        rules = { "category" => "stock", "buy" => [rule.merge("comparator" => "is_below", "threshold" => 30)],
                  "sell" => [rule.merge("comparator" => "is_above", "threshold" => 90)] }
        Arena::StrategyRegistry.config_for("custom_rules", rules)
      end
    end

    # Nine of its ten trades won: enough for a win rate and averages.
    trait :often_right do
      closed_trades_count { 10 }
      winning_trades_count { 9 }
      average_win_pct { 1.5 }
      average_loss_pct { -8 }
      days_invested_pct { 20 }
    end

    # Less than holding the S&P 500, with a smaller fall, beside the mix that fell as much: worked out by hand in
    # spec/models/arena/same_fall_spec.rb. The S&P 500 halves, comes back, then gains 21%.
    trait :calmer do
      succeeded
      starts_on { Date.new(2024, 1, 2) }
      ends_on { Date.new(2026, 1, 2) }
      benchmark_symbol { "SPY" }
      benchmark { [["2024-01-02", 100_000.0], ["2024-07-01", 50_000.0], ["2025-01-02", 100_000.0], ["2026-01-02", 121_000.0]] }
      equity { [["2024-01-02", 100_000.0], ["2024-07-01", 80_000.0], ["2025-01-02", 90_000.0], ["2026-01-02", 104_000.0]] }

      after(:build) do |backtest|
        curves = [backtest.equity, backtest.benchmark]
        final_value, held_value = curves.map { |points| points.last.last }
        fall, held_fall = curves.map { |points| Arena::EquityCurve.max_drawdown_pct(points) }
        backtest.assign_attributes(final_value: final_value, total_return_pct: Arena::Backtest.return_pct(final_value),
                                   benchmark_return_pct: Arena::Backtest.return_pct(held_value), max_drawdown_pct: fall,
                                   benchmark_max_drawdown_pct: held_fall,
                                   **Arena::SameFall.new(fall_pct: fall, benchmark: backtest.benchmark).columns)
      end
    end

    # The stored result of a ready-made strategy, belonging to nobody.
    trait :example do
      succeeded
      transient { sides { {} } } # the day of each trade and its side
      user { nil }
      example_key { "golden_cross" }
      strategy_key { "custom_rules" }
      horizon { "continuous" }
      config do
        Arena::StrategyRegistry.config_for("custom_rules", Arena::Example.find(example_key, example_symbol).config)
      end
      benchmark_symbol { example_symbol || "SPY" }
      ends_on { Date.new(2025, 4, 30) }
      equity { [["2025-03-03", 100_000.0], ["2025-04-30", 112_000.0]] }
      benchmark { [["2025-03-03", 100_000.0], ["2025-04-30", 105_000.0]] }
      benchmark_return_pct { 5 }
      max_drawdown_pct { -20 }
      benchmark_max_drawdown_pct { -30 }

      after(:build) do |backtest|
        symbol = backtest.example_symbol
        create(:stock, symbol: symbol, asset_values_count: 2) unless symbol.nil? || Asset.exists?(symbol: symbol)
      end

      after(:create) do |backtest, context|
        trades = context.sides.map { |day, side| { "executed_on" => day, "side" => side, "cash_delta" => "10000", "fee" => "5" } }
        next if trades.empty?

        backtest.rounds.create!(position: 1, started_on: backtest.starts_on, status: "open", starting_cash: 100_000,
                                fees_paid: 0, trades_count: trades.size, trades: trades)
      end
    end

    # A famous strategy tested from the first day its funds allow, without costs, belonging to nobody.
    trait :book do
      example
      example_key { "book_ninety_ten" }
      strategy_key { Arena::Book.find(example_key).strategy_key }
      config { Arena::Book.find(example_key).full_config }

      after(:build) do |backtest|
        symbols = Arena::Book.find(backtest.example_key).symbols
        (symbols - Asset.where(symbol: symbols).pluck(:symbol)).each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
      end
    end

    # The stored result of a well-known strategy, a mix or a rotation, belonging to nobody.
    trait :classic do
      example
      example_key { "sixty_forty" }
      strategy_key { Arena::Classic.find(example_key).strategy_key }
      starts_on { Arena::Classic::STARTS_ON }
      config { Arena::Classic.find(example_key).full_config }

      after(:build) do |backtest|
        symbols = Arena::Classic.find(backtest.example_key).symbols
        (symbols - Asset.where(symbol: symbols).pluck(:symbol)).each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
      end
    end
  end
end
