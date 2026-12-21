# frozen_string_literal: true

FactoryBot.define do
  factory :arena_agent, class: "Arena::Agent" do
    sequence(:name) { |n| "Agent #{n}" }
    sequence(:slug) { |n| "agent-#{n}" }
    strategy_key { "momentum_5d" }
    horizon { "week" }
    config { {} }
    active { true }
    public { true }

    # Public by default, which takes a Pro owner.
    trait :owned do
      user factory: %i[user pro]
    end

    # A user's private sandbox agent: continuous, never settles, owner-only.
    trait :private_agent do
      user
      public { false }
      horizon { "continuous" }
    end

    trait :public_agent do
      public { true }
    end
  end
end
