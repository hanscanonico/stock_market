# frozen_string_literal: true

class AssetDescriptionBatch < ApplicationRecord
  validates :anthropic_batch_id, presence: true, uniqueness: true

  scope :unimported, -> { where(imported_at: nil) }
end
