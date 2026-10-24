# frozen_string_literal: true

# Local record of one Anthropic Message Batch submitted to generate asset
# descriptions. Batches take up to 24h to end, so submission and import are
# separate steps; imported_at marks a batch whose results are already stored.
class AssetDescriptionBatch < ApplicationRecord
  validates :anthropic_batch_id, presence: true, uniqueness: true

  scope :unimported, -> { where(imported_at: nil) }
end
