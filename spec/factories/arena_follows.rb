# frozen_string_literal: true

FactoryBot.define do
  # Needs its stored test, which says the position it starts from.
  factory :arena_follow, class: "Arena::Follow" do
    user
    example_key { "golden_cross" }
    example_symbol { "SPY" }
  end
end
