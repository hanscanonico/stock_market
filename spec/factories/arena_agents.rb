# frozen_string_literal: true

FactoryBot.define do
  factory :arena_agent, class: "Arena::Agent" do
    sequence(:name) { |n| "Agent #{n}" }
    sequence(:slug) { |n| "agent-#{n}" }
    strategy_key { "momentum_5d" }
    horizon { "day" }
    config { {} }
    active { true }
  end
end
