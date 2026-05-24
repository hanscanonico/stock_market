# frozen_string_literal: true

FactoryBot.define do
  factory :user_chart_preference do
    user
    asset { nil }
    enabled_indicators { [] }
  end
end
