# frozen_string_literal: true

FactoryBot.define do
  factory :outbox_event do
    transient do
      asset { association(:stock) }
    end

    event_type { OutboxEvent::ASSET_DATA_UPDATED }
    aggregate_type { "Asset" }
    aggregate_id { asset.id }
    payload { { symbol: asset.symbol } }

    trait :processed do
      processed_at { Time.current }
    end
  end
end
