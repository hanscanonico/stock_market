# frozen_string_literal: true

FactoryBot.define do
  factory :arena_trade, class: "Arena::Trade" do
    round factory: %i[arena_round]
    asset factory: %i[stock]
    side { "buy" }
    shares { 100 }
    price { 50 }
    fee { 5 }
    cash_delta { -5000 }
    executed_on { Date.current }
  end
end
