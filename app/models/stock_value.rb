# frozen_string_literal: true

class StockValue < ApplicationRecord
  belongs_to :stock

  validates :date, presence: true
  validates :open, :high, :low, :close, :volume, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :dividends, :stock_splits, numericality: { greater_than_or_equal_to: 0 }

  validates :date, uniqueness: { scope: :stock_id }

  scope :recent, -> { order(date: :desc) }
  scope :by_date_range, ->(start_date, end_date) { where(date: start_date..end_date) }
  scope :latest, -> { order(date: :desc).limit(1) }

  def daily_return
    return nil if open.zero?

    ((close - open) / open * 100).round(2)
  end

  def price_change
    close - open
  end
end
