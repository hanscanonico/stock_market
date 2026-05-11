# frozen_string_literal: true

FactoryBot.define do
  factory :bond, class: "Asset" do
    sequence(:symbol) { |n| "BOND#{n}" }
    sequence(:name)   { |n| "Bond #{n}" }
    description { "A bond" }
    currency { "USD" }
    assetable { association :assets_bond }
  end
end
