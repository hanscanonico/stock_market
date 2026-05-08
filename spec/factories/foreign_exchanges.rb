# frozen_string_literal: true

FactoryBot.define do
  factory :foreign_exchange, class: "Assets::ForeignExchange" do
    sequence(:symbol) { |n| "FX#{n}" }
    sequence(:name)   { |n| "Foreign Exchange #{n}" }
    description       { "A foreign exchange" }
  end
end
