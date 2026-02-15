# frozen_string_literal: true

FactoryBot.define do
  factory :crypto do
    sequence(:symbol) { |n| "CRYPTO#{n}" }
    sequence(:name) { |n| "Crypto Asset #{n}" }
    description { "A cryptocurrency" }
  end
end
