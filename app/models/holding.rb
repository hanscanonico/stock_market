# frozen_string_literal: true

class Holding < ApplicationRecord
  belongs_to :user
  belongs_to :asset, polymorphic: true

  validates :asset_type, inclusion: { in: -> { Assets::Base.asset_classes.map(&:name) } }
  validates :shares, numericality: { greater_than: 0 }
  validates :average_price, numericality: { greater_than_or_equal_to: 0 }
  validates :asset_id, uniqueness: { scope: %i[user_id asset_type] }

  delegate :current_price, to: :asset

  def current_value
    return nil if current_price.nil?

    shares * current_price
  end

  def total_cost
    shares * average_price
  end

  def gain_loss
    return nil if current_value.nil?

    current_value - total_cost
  end

  def gain_loss_percent
    return nil if gain_loss.nil?
    return 0 if total_cost.zero?

    (gain_loss / total_cost) * 100
  end
end
