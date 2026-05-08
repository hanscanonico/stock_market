# frozen_string_literal: true

FactoryBot.define do
  factory :bond, class: "Assets::Bond" do
    sequence(:symbol) { |n| "BOND#{n}" }
    sequence(:name)   { |n| "Bond #{n}" }
    description       { "A bond" }
  end
end
