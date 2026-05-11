# frozen_string_literal: true

FactoryBot.define do
  factory :commodity, class: "Asset" do
    sequence(:symbol) { |n| "CMDTY#{n}" }
    sequence(:name)   { |n| "Commodity #{n}" }
    description { "A commodity" }
    currency { "USD" }
    assetable { association :assets_commodity }
  end
end
