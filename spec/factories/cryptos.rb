# frozen_string_literal: true

FactoryBot.define do
  factory :crypto, class: "Assets::Crypto" do
    sequence(:symbol) { |n| "CRYPTO#{n}" }
    sequence(:name) { |n| "Crypto Asset #{n}" }
    description { "A cryptocurrency" }
  end
end
