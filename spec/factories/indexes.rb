# frozen_string_literal: true

FactoryBot.define do
  factory :index, class: "Asset" do
    sequence(:symbol) { |n| "IDX#{n}" }
    sequence(:name)   { |n| "Index #{n}" }
    description { "An index" }
    currency { "USD" }
    assetable { association :assets_index }
  end
end
