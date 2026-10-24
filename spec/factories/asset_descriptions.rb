# frozen_string_literal: true

FactoryBot.define do
  factory :asset_description do
    asset factory: :stock
    locale { "en" }
    body { "#{asset.name} is a listed company.\n\nIts price follows earnings and the wider market." }
    model { "claude-opus-5-5" }
    generated_at { Time.current }
  end

  factory :asset_description_batch do
    sequence(:anthropic_batch_id) { |n| "msgbatch_factory_#{n}" }
    status { "in_progress" }
    request_count { 2 }
    submitted_at { Time.current }
  end
end
