# frozen_string_literal: true

class UserLayoutPreference < ApplicationRecord
  # Canonical set and default order of the reorderable blocks on the asset show
  # view. The source of truth for which block keys exist.
  DEFAULT_BLOCK_ORDER = %w[returns filter chart comparison stats].freeze

  belongs_to :user

  validate :block_order_format

  # Reconcile the saved order with the canonical default: keep the saved order
  # for keys that still exist, append any new canonical keys at the end, and drop
  # unknown keys. Keeps old rows valid as the block set evolves over time.
  def ordered_keys
    saved = Array(block_order).select { |k| DEFAULT_BLOCK_ORDER.include?(k) }.uniq
    saved + (DEFAULT_BLOCK_ORDER - saved)
  end

  private

  def block_order_format
    return if block_order.is_a?(Array) &&
              block_order.all? { |k| DEFAULT_BLOCK_ORDER.include?(k) }

    errors.add(:block_order, :invalid)
  end
end
