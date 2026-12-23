# frozen_string_literal: true

FactoryBot.define do
  factory :arena_round, class: "Arena::Round" do
    agent factory: %i[arena_agent]
    horizon { agent.horizon }
    started_on { Date.current }
    ends_on { Date.current }
    starting_cash { 100_000 }
    cash_balance { 100_000 }
    status { "open" }

    trait :settled do
      status { "settled" }
      final_value { 105_000 }
      return_pct { 5.0 }
    end

    # Finished and played from its first day, so a record counts it. +day+ is any day of its calendar block.
    trait :on_record do
      transient { day { Date.current - 40 } }

      settled
      started_on { Arena::Calendar.window_for(horizon, day)[:started_on] }
      ends_on { Arena::Calendar.window_for(horizon, day)[:ends_on] }
      benchmark_return_pct { 1 }
    end
  end
end
