# frozen_string_literal: true

FactoryBot.define do
  # Saved without the checks of a new contest, so that one can start on any day.
  factory :contest do
    sequence(:name) { |n| "Contest #{n}" }
    months { 3 }
    starts_on { Contest.default_first_day }
    ends_on { Contest.last_day(starts_on, months) }

    to_create { |contest| contest.save!(validate: false) }
  end

  factory :contest_player do
    contest
    sequence(:nickname) { |n| "Player #{n}" }
    asset_ids { Array.new(ContestPlayer::PICKS) { create(:stock, current_price_date: Date.current).id } }

    to_create { |player| player.save!(validate: false) }
  end
end
