# frozen_string_literal: true

FactoryBot.define do
  factory :arena_position, class: "Arena::Position" do
    round factory: %i[arena_round]
    asset factory: %i[stock]
    shares { 100 }
    entry_price { 50 }
    entry_usd_price { entry_price }
    entry_date { Date.current }
    weight { 0.2 }
    status { "open" }
  end
end
