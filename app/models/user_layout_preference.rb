# frozen_string_literal: true

class UserLayoutPreference < ApplicationRecord
  # Canonical set and default order of the reorderable blocks on the asset show
  # view. The source of truth for which block keys exist.
  DEFAULT_BLOCK_ORDER = %w[chart stats].freeze

  belongs_to :user

  validate :block_order_format

  def self.order_for(user) = user&.layout_preference&.ordered_keys || DEFAULT_BLOCK_ORDER

  # Keeps old rows valid as the block set evolves: unknown keys drop, new ones append.
  def ordered_keys = (Array(block_order) & DEFAULT_BLOCK_ORDER) | DEFAULT_BLOCK_ORDER

  private

  def block_order_format
    return if block_order.is_a?(Array) &&
              block_order.all? { |k| DEFAULT_BLOCK_ORDER.include?(k) }

    errors.add(:block_order, :invalid)
  end
end
