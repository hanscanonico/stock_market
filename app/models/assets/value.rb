# frozen_string_literal: true

module Assets
  class Value < ApplicationRecord
    self.table_name = "asset_values"

    belongs_to :asset, counter_cache: :asset_values_count

    %i[open high low close].each { |field| attribute field, PriceType.new }

    after_commit :update_asset_cache, on: [:create, :update]

    validates :date, presence: true
    validates :open, :high, :low, :close, :volume, presence: true, numericality: { greater_than_or_equal_to: 0 }
    validates :dividends, :stock_splits, numericality: { greater_than_or_equal_to: 0 }

    validates :date, uniqueness: { scope: :asset_id }

    validates :high, comparison: { greater_than_or_equal_to: :low }, if: :prices_present?
    validate :date_not_in_future

    scope :recent, -> { order(date: :desc) }
    scope :chronological, -> { order(date: :asc) }
    scope :on_or_before, ->(date) { where(date: ..date) }
    scope :before, ->(date) { where(date: ...date) }
    scope :splits, -> { where.not(stock_splits: [0, 1]) }
    scope :by_date_range, lambda { |start_date, end_date|
      scope = all
      scope = scope.where(date: start_date..) if start_date
      scope = scope.on_or_before(end_date) if end_date
      scope.chronological
    }

    CLOSES_SQL = <<~SQL.squish
      SELECT wanted.day, asset.id, latest.close
      FROM unnest(ARRAY[:dates]::date[]) AS wanted(day)
      CROSS JOIN unnest(ARRAY[:asset_ids]::bigint[]) AS asset(id)
      CROSS JOIN LATERAL (
        SELECT close
        FROM asset_values
        WHERE asset_values.asset_id = asset.id AND asset_values.date BETWEEN wanted.day - :max_age AND wanted.day
        ORDER BY asset_values.date DESC
        LIMIT 1
      ) latest
    SQL

    # { asset_id => last close on or before +date+ }, leaving out those more than +max_age+ days old.
    def self.closes_at(date, **) = closes_at_each([date], **).fetch(date)

    # The same for several dates, in one query: { date => { asset_id => close } }.
    def self.closes_at_each(dates, asset_ids:, max_age:)
      sql = sanitize_sql([CLOSES_SQL, { dates: dates.uniq, asset_ids: asset_ids, max_age: max_age }])
      rows = with_connection { |connection| connection.select_rows(sql, "#{name} Load") }
      closes = rows.group_by(&:first).transform_values { |found| found.to_h { |_, id, close| [id, close] } }
      dates.index_with { |date| closes.fetch(date, {}) }
    end

    # What charts and indicators read of a day. An index has over 20,000: records take 1.6 times as long to read.
    BAR_COLUMNS = %i[date open high low close volume].freeze
    # +day_before+ is a bar of its own under a day in progress, as long as its close isn't stored.
    Bar = Struct.new(*BAR_COLUMNS, :day_before) do
      def days = [day_before, self].compact
    end

    def self.bars = pluck(*BAR_COLUMNS).map { |row| Bar.new(*row) }

    # A day still in progress, as if it ended at +price+. The source can send a price before the high or low it makes.
    # After a day known by its close alone, +close_before+, no indicator can read a high and low.
    def self.bar_ending_at(price, on:, low: nil, high: nil, close_before: nil)
      close, low, high, close_before = [price, low, high, close_before].map { type_for_attribute(:close).cast(it) }
      bar = Bar.new(date: on, close: close)
      if close_before
        bar.day_before = Bar.new(date: on.yesterday, close: close_before)
      elsif low && high
        bar.low, bar.high = [low, high, close].minmax
      end
      bar
    end

    # Only the columns indicators and the Arena read, and no records: a screen can read 750,000 bars.
    TrailingBar = Struct.new(:id, :asset_id, :date, :open, :high, :low, :close, :volume)
    TRAILING_SQL = <<~SQL.squish
      SELECT recent.*
      FROM unnest(ARRAY[:asset_ids]::bigint[]) AS wanted(asset_id)
      CROSS JOIN LATERAL (
        SELECT #{TrailingBar.members.join(', ')}
        FROM asset_values
        WHERE asset_values.asset_id = wanted.asset_id AND asset_values.date <= COALESCE(CAST(:as_of AS date), 'infinity')
        ORDER BY asset_values.date DESC
        LIMIT :count
      ) recent
      ORDER BY recent.date
    SQL

    # Each asset's last count rows on or before as_of (no bound when nil), oldest first, in one query.
    def self.trailing_by_asset(asset_ids, count, as_of: nil)
      return {} if asset_ids.empty? || count.zero?

      sql = sanitize_sql([TRAILING_SQL, { asset_ids: asset_ids, count: count, as_of: as_of }])
      rows = with_connection { |connection| connection.select_rows(sql, "#{name} Load") }
      rows.map { |row| TrailingBar.new(*row) }.group_by(&:asset_id)
    end

    def self.price_stats(values)
      return nil unless values.size > 1

      change = PriceChange.new(first_price: values.first.close, last_price: values.last.close)
      {
        first_price: change.first_price,
        last_price: change.last_price,
        price_change: change.change,
        percent_change: change.percent_change,
        points: change.points
      }
    end

    def change_percent_since(prior)
      return if prior.nil? || prior.close.zero?

      ((close - prior.close) / prior.close * 100).round(2)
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
