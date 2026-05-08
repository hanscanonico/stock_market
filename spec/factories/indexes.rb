# frozen_string_literal: true

FactoryBot.define do
  factory :index, class: "Assets::Index" do
    sequence(:symbol) { |n| "IDX#{n}" }
    sequence(:name) { |n| "Index #{n}" }
    description { "An index" }
  end
end
