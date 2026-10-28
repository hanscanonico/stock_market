# frozen_string_literal: true

FactoryBot.define do
  factory :arena_decision, class: "Arena::Decision" do
    association :agent, factory: :arena_agent, strategy_key: "claude_opus"
    as_of { Date.current }
    model { "claude-opus-5-5" }
    status { "succeeded" }
    picks { [] }
    rationale { "Riding the strongest trends." }
    input_tokens { 1200 }
    output_tokens { 300 }

    trait :failed do
      status { "failed" }
      rationale { nil }
      error_message { "Anthropic::Errors::InternalServerError: overloaded" }
    end
  end
end
