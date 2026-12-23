# frozen_string_literal: true

FactoryBot.define do
  factory :arena_setting_result, class: "Arena::SettingResult" do
    example_key { "200_day_average" }
    example_symbol { "SPY" }
    starts_on { Date.new(2016, 12, 21) }
    data_through { Date.new(2026, 12, 21) }
    final_value { 200_000 }

    transient { moved { nil } }

    # The same test with each number moved: +moved+ gives the final values, for each number then each step.
    trait :with_moves do
      after(:create) do |usual, evaluator|
        config = Arena::Example.find(usual.example_key, usual.example_symbol).config
        moves = Arena::Setting.all_in(config).product(Arena::SettingResult::STEPS)
        moves.zip(evaluator.moved || []) do |(setting, step), value|
          Arena::SettingResult.create!(usual.attributes.except("id").merge(setting.to_h).merge(
            step: step, final_value: value || usual.final_value
          ))
        end
      end
    end
  end
end
