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
    scope :by_date_range, lambda { |start_date, end_date|
      scope = if start_date.nil? && end_date.nil?
                all
              elsif start_date.nil?
                where(date: ..end_date)
              elsif end_date.nil?
                where(date: start_date..)
              else
                where(date: start_date..end_date)
              end
      scope.order(date: :asc)
    }
    scope :by_date_range_ordered, lambda { |start_date, end_date|
      by_date_range(start_date, end_date).order(date: :asc)
    }
    scope :latest, -> { order(date: :desc).limit(1) }

    def self.price_stats(values)
      return nil unless values.size > 1

      first_price = values.first.close
      last_price  = values.last.close
      change      = last_price - first_price
      {
        first_price: first_price,
        last_price: last_price,
        price_change: change,
        percent_change: first_price.zero? ? 0 : (change / first_price * 100)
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
