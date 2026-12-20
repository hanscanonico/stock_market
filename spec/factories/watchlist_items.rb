# frozen_string_literal: true

FactoryBot.define do
  factory :watchlist_item do
    user
    asset factory: %i[stock]
  end
end
