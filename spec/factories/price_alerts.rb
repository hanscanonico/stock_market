# frozen_string_literal: true

FactoryBot.define do
  factory :price_alert do
    user
    asset factory: %i[stock]

    price     { 110 }
    direction { "rise" }
    armed_at  { Time.current }
    scale_on  { Date.current }
    closes_from { scale_on }
    range_from { closes_from&.next_day }
  end
end
