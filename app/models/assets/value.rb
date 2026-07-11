# frozen_string_literal: true

module Assets
  class Value < ApplicationRecord
    self.table_name = "asset_values"

    belongs_to :asset, counter_cache: :asset_values_count

    after_commit :update_asset_cache, on: [:create, :update]

    validates :date, presence: true
    validates :open, :high, :low, :close, :volume, presence: true, numericality: { greater_than_or_equal_to: 0 }
    validates :dividends, :stock_splits, numericality: { greater_than_or_equal_to: 0 }

    validates :date, uniqueness: { scope: :asset_id }

    # Business rule validations
    validates :high, comparison: { greater_than_or_equal_to: :low }, if: :prices_present?
    validate :date_not_in_future

    scope :recent, -> { order(date: :desc) }
    scope :chronological, -> { order(date: :asc) }
    scope :on_or_before, ->(date) { where(date: ..date) }
    scope :before, ->(date) { where(date: ...date) }
    scope :by_date_range, lambda { |start_date, end_date|
      scope = all
      scope = scope.where(date: start_date..) if start_date
      scope = scope.on_or_before(end_date) if end_date
      scope.chronological
    }
    scope :latest, -> { order(date: :desc).limit(1) }

    # The final +count+ rows in chronological order — the recent window
    # indicator math consumes. Returns an Array (.last(n) on an asc-ordered
    # relation executes the query).
    def self.trailing(count)
      chronological.last(count)
    end

    def self.price_stats(values)
      return nil unless values.size > 1

      change = PriceChange.new(first_price: values.first.close, last_price: values.last.close)
      {
        first_price: change.first_price,
        last_price: change.last_price,
        price_change: change.change,
        percent_change: change.percent_change
      }
    end

    def daily_return
      return nil if open.zero?

      ((close - open) / open * 100).round(2)
    end

    def price_change
      close - open
    end

    private

    def update_asset_cache
      asset.refresh_price_cache!
    end

    def prices_present?
      high.present? && low.present? && open.present? && close.present?
    end

    def date_not_in_future
      return unless date.present? && date > Date.current

      errors.add(:date, :future)
    end
  end
end
