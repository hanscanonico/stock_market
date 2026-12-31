# frozen_string_literal: true

FactoryBot.define do
  factory :consumer_price do
    series_id { PriceIndex::SERIES.fetch("USD") }
    sequence(:month) { |n| Date.new(1990, 1) >> n }
    level { 100 }
  end
end
