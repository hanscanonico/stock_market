# frozen_string_literal: true

FactoryBot.define do
  factory :cross_email do
    sequence(:email) { |n| "reader#{n}@example.com" }
    asset { association :index }
    golden { true }
    after_date { Date.new(2024, 1, 1) }
    locale { "en" }

    trait :confirmed do
      confirmed_at { 1.day.ago }
    end
  end
end
