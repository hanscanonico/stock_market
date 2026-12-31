# frozen_string_literal: true

FactoryBot.define do
  factory :letter do
    sequence(:email) { |n| "writer#{n}@example.com" }
    body { "Keep buying every month. Don't sell." }
    fall { 10 }
    locale { "en" }
    written_on { Date.current }

    trait :confirmed do
      confirmed_at { 1.day.ago }
      after_date { 2.days.ago.to_date }
    end
  end
end
