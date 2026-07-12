# frozen_string_literal: true

FactoryBot.define do
  factory :asset_sync_run do
    source { "schedule" }
    category { nil }
    only_synced { false }
    status { "running" }
    total_count { 3 }
    succeeded_count { 0 }
    failed_count { 0 }

    trait :completed do
      status { "completed" }
      succeeded_count { 3 }
      finished_at { Time.current }
    end

    trait :stalled do
      status { "running" }
      created_at { (AssetSyncRun::STALE_AFTER + 1.hour).ago }
    end
  end
end
