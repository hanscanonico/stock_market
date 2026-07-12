# frozen_string_literal: true

FactoryBot.define do
  factory :asset_sync_attempt do
    association :run, factory: :asset_sync_run
    sequence(:symbol) { |n| "SYM#{n}" }
    category { "stock" }
    status { "succeeded" }
    attempt_number { 1 }
    data_through { Date.current }

    trait :failed do
      status { "failed" }
      data_through { nil }
      error_class { "Assets::PythonScriptRunnerService::Error" }
      error_message { "Timeout after 300s" }
    end
  end
end
