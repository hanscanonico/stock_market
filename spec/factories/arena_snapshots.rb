# frozen_string_literal: true

FactoryBot.define do
  factory :arena_snapshot, class: "Arena::Snapshot" do
    round factory: %i[arena_round]
    date { Date.current }
    total_value { 100_000 }
  end
end
