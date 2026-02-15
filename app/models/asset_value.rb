# frozen_string_literal: true

class AssetValue < ApplicationRecord
  belongs_to :asset, polymorphic: true, counter_cache: :asset_values_count

  after_commit :update_asset_cache, on: [:create, :update]

  validates :date, presence: true
  validates :open, :high, :low, :close, :volume, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :dividends, :stock_splits, numericality: { greater_than_or_equal_to: 0 }

  validates :date, uniqueness: { scope: [:asset_type, :asset_id] }

  # Business rule validations
  validates :high, comparison: { greater_than_or_equal_to: :low }, if: :prices_present?
  validates :high, comparison: { greater_than_or_equal_to: :open }, if: :prices_present?
  validates :high, comparison: { greater_than_or_equal_to: :close }, if: :prices_present?
  validates :low, comparison: { less_than_or_equal_to: :open }, if: :prices_present?
  validates :low, comparison: { less_than_or_equal_to: :close }, if: :prices_present?
  validate :date_not_in_future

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

  private

  def update_asset_cache
    AssetCacheUpdater.call(asset)
  end

  def prices_present?
    high.present? && low.present? && open.present? && close.present?
  end

  def date_not_in_future
    return unless date.present? && date > Date.current

    errors.add(:date, "cannot be in the future")
  end
end
