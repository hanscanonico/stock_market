# frozen_string_literal: true

# One terminal outcome of syncing a single asset — success or a failure that
# survived all retries. attempt_number records how many tries it took, so a value
# above 1 marks an asset that only recovered after retrying. data_through carries
# the freshness signal (the latest data date pulled) on success; error_class /
# error_message carry the "why" on failure.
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
