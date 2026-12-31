# frozen_string_literal: true

FactoryBot.define do
  factory :arena_monkey_band, class: "Arena::MonkeyBand" do
    horizon { "week" }
    started_on { Date.new(2026, 12, 7) }
    ends_on { started_on + 6 }
    lines { { started_on.iso8601 => [-1.5, 0.2, 2.5] } }
  end
end
