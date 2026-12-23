# frozen_string_literal: true

FactoryBot.define do
  factory :arena_settings_check, class: "Arena::SettingsCheck" do
    backtest factory: %i[arena_backtest own_rules]

    # Every version ran: the original ended at 110,000, and a change of n% added n thousand dollars.
    trait :succeeded do
      status { "succeeded" }

      after(:create) do |check|
        check.missing.each { |setting, step| check.add(setting, step, 110_000 + (step.to_i * 1000)) }
      end
    end
  end
end
