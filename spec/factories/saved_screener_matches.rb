# frozen_string_literal: true

FactoryBot.define do
  factory :saved_screener_match do
    association :saved_screener
    association :asset, factory: :stock

    first_matched_on { Date.current }
    last_matched_on  { Date.current }
  end
end
