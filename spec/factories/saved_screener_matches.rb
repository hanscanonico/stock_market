# frozen_string_literal: true

FactoryBot.define do
  factory :saved_screener_match do
    saved_screener
    asset factory: %i[stock]

    first_matched_on { Date.current }
    last_matched_on  { Date.current }
  end
end
