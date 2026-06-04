# frozen_string_literal: true

FactoryBot.define do
  factory :arena_round, class: "Arena::Round" do
    association :agent, factory: :arena_agent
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
  end
end
