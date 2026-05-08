# frozen_string_literal: true

FactoryBot.define do
  factory :etf, class: "Assets::Etf" do
    sequence(:symbol) { |n| "ETF#{n}" }
    sequence(:name)   { |n| "ETF Fund #{n}" }
    description       { "An ETF" }
  end
end
