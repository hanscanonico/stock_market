# frozen_string_literal: true

class StockValue < ApplicationRecord
  belongs_to :stock, counter_cache: true

  validates :date, presence: true
  validates :open, :high, :low, :close, :volume, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :dividends, :stock_splits, numericality: { greater_than_or_equal_to: 0 }

  validates :date, uniqueness: { scope: :stock_id }

  scope :recent, -> { order(date: :desc) }
  scope :by_date_range, lambda { |start_date, end_date|
    return all if start_date.nil? && end_date.nil?
    return where(date: ..end_date) if start_date.nil?
    return where(date: start_date..) if end_date.nil?

    where(date: start_date..end_date)
  }
  scope :by_date_range_ordered, lambda { |start_date, end_date|
    by_date_range(start_date, end_date).order(date: :asc)
  }
  scope :latest, -> { order(date: :desc).limit(1) }

  def daily_return
    return nil if open.zero?

    ((close - open) / open * 100).round(2)
  end

  def price_change
    close - open
  end
end
