# frozen_string_literal: true

FactoryBot.define do
  factory :arena_trade, class: "Arena::Trade" do
    association :round, factory: :arena_round
    association :asset, factory: :stock
    side { "buy" }
    shares { 100 }
    price { 50 }
    fee { 5 }
    cash_delta { -5000 }
    executed_on { Date.current }
  end
end
