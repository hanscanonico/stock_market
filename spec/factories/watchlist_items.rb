# frozen_string_literal: true

FactoryBot.define do
  factory :watchlist_item do
    association :user
    association :asset, factory: :stock
  end
end
