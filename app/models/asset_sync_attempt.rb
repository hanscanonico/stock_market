# frozen_string_literal: true

# Terminal outcome only (success, or failure after all retries); attempt_number > 1 marks a recovery.
class AssetSyncAttempt < ApplicationRecord
  STATUSES = %w[succeeded failed].freeze

  belongs_to :run, class_name: "AssetSyncRun", foreign_key: :asset_sync_run_id,
                   optional: true, inverse_of: :attempts
  belongs_to :asset, optional: true

  enum :status, STATUSES.index_with { |s| s }, prefix: true

  validates :symbol, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :attempt_number, numericality: { only_integer: true, greater_than: 0 }

  scope :recent, -> { order(created_at: :desc) }
end
