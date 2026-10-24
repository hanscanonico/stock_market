# frozen_string_literal: true

class UserLayoutPreference < ApplicationRecord
  # Canonical set and default order of the reorderable blocks on the asset show
  # view. The source of truth for which block keys exist.
  DEFAULT_BLOCK_ORDER = %w[returns filter chart comparison stats].freeze

  belongs_to :user

  validate :block_order_format

  # Keeps old rows valid as the block set evolves: unknown keys drop, new ones append.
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
