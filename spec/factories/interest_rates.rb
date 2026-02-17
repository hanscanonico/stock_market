# frozen_string_literal: true

FactoryBot.define do
  factory :interest_rate do
    sequence(:symbol) { |n| "RATE#{n}" }
    sequence(:name)   { |n| "Interest Rate #{n}" }
    description       { "An interest rate" }
  end
end
