# frozen_string_literal: true

FactoryBot.define do
  factory :commodity, class: "Assets::Commodity" do
    sequence(:symbol) { |n| "CMDTY#{n}" }
    sequence(:name)   { |n| "Commodity #{n}" }
    description       { "A commodity" }
  end
end
