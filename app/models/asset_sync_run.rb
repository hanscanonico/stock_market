# frozen_string_literal: true

# Durable record of one bulk market-data sync — a scheduled DailyAssetUpdateJob
# fan-out or an admin-triggered bulk sync. It answers the operational question the
# old fire-and-forget flow could not: "did last night's sync finish, and how many
# assets failed?" Each enqueued SingleAssetUpdateJob folds its terminal outcome
# back in via #record_outcome!, and the run flips to completed once every asset
# has reported.
class AssetSyncRun < ApplicationRecord
  STATUSES = %w[running completed].freeze
  SOURCES = %w[schedule admin].freeze
  STALE_AFTER = 6.hours

  has_many :attempts, class_name: "AssetSyncAttempt", dependent: :destroy, inverse_of: :run

  enum :status, STATUSES.index_with { |s| s }, prefix: true

  validates :source, inclusion: { in: SOURCES }
  validates :total_count, :succeeded_count, :failed_count,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :recent, -> { order(created_at: :desc) }
  # A run that never reported all its outcomes — the signature of lost/crashed
  # jobs, surfaced on the freshness dashboard instead of sitting invisible.
  scope :stalled, -> { status_running.where(created_at: ...STALE_AFTER.ago) }

  def self.start!(source:, category:, only_synced:, total_count:)
    create!(
      source: source, category: category, only_synced: only_synced, total_count: total_count,
      # An empty run has nothing to wait for — mark it done immediately.
      status: total_count.zero? ? "completed" : "running",
      finished_at: total_count.zero? ? Time.current : nil
    )
  end

  # Atomically fold one asset's terminal outcome into the tallies and complete the
  # run once every enqueued asset has reported. Serialized per row so concurrent
  # SingleAssetUpdateJobs can't lose an increment or double-complete the run.
  def record_outcome!(succeeded:)
    with_lock do
      increment(succeeded ? :succeeded_count : :failed_count)
      if !status_completed? && reported_count >= total_count
        self.status = "completed"
        self.finished_at = Time.current
      end
      save!
    end
  end

  def reported_count
    succeeded_count + failed_count
  end

  def pending_count
    [total_count - reported_count, 0].max
  end

  def stalled?
    status_running? && created_at < STALE_AFTER.ago
  end
end
