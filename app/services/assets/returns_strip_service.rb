# frozen_string_literal: true

module Assets
  # One ordered query; anchor closes are found by in-memory binary search, not per-window queries.
  class ReturnsStripService
    include Callable

    # No 1D: the price hero's change pill is the canonical "since prior close" figure.
    WINDOWS = [
      { label: "1W",  anchor: ->(today) { today - 7 } },
      { label: "1M",  anchor: ->(today) { today - 30 } },
      { label: "3M",  anchor: ->(today) { today - 91 } },
      # Not January 1, a day that crypto trades: a year counts from the last close of the one before.
      { label: "YTD", anchor: ->(today) { today.prev_year.end_of_year } },
      { label: "1Y",  anchor: ->(today) { today - 365 } },
      { label: "3Y",  anchor: ->(today) { today - 1095 } },
      { label: "5Y",  anchor: ->(today) { today - 1826 } }
    ].freeze

    # In the first days of January the newest session is still last year's, and so is the year to date.
    def self.start_of(window, today:, session:)
      follows_session = window[:label] == "YTD" && session >= today - Asset::STALE_AFTER_DAYS
      window[:anchor].call(follows_session ? session : today)
    end

    # A year to date that ends in an earlier year covers that one, so the pages name it instead.
    def self.finished_year(window, today:, session:)
      session.year if window[:label] == "YTD" && session.year < today.year
    end

    # +newest+ is the date and price of a session whose close isn't stored yet.
    def initialize(asset:, source_currency: nil, target_currency: nil, newest: nil, today: Date.current)
      @asset = asset
      @newest = newest
      @source_currency = source_currency || asset.currency
      @target_currency = target_currency || @source_currency
      @today = today
    end

    def call
      history = ordered_history
      return nil if history.empty?

      history << @newest if @newest && @newest.first > history.last.first
      latest = history.last
      WINDOWS.map { |window| build_cell(window, history, latest) }
    end

    private

    def ordered_history
      @ordered_history ||= if @source_currency == @target_currency
                             needed_values.pluck(:date, :close)
                           else
                             converted = Currencies::ConverterService.call(
                               asset_values: needed_values,
                               source_currency: @source_currency,
                               target_currency: @target_currency
                             )
                             converted.map { |v| [v.date, v.close] }
                           end
    end

    # The S&P 500 has a century of closes, and an open page asks every 15 seconds.
    def needed_values
      earliest = WINDOWS.map { |window| window[:anchor].call(@today) }.min
      first_needed = @asset.asset_values.where(date: ..earliest).maximum(:date) || earliest
      @asset.asset_values.where(date: first_needed..).order(date: :asc)
    end

    def build_cell(window, history, latest)
      start = self.class.start_of(window, today: @today, session: latest.first)
      anchor_close = close_with_a_later_bar(history, start)

      cell = { label: window[:label], until: latest.first }
      return { **cell, value: nil, available: false } if anchor_close.nil?

      change = ((latest.last - anchor_close) / anchor_close.to_f) * 100
      { **cell, year: self.class.finished_year(window, today: @today, session: latest.first),
                value: change, difference: latest.last - anchor_close, available: true }
    end

    # Nil on the last bar: its return would be a false 0% for an asset that stopped trading.
    def close_with_a_later_bar(history, target)
      next_index = history.bsearch_index { |(date, _close)| date > target }
      history[next_index - 1].last if next_index&.positive?
    end
  end
end
