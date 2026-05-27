# frozen_string_literal: true

module Assets
  # Compute 7 percent-change windows (1D…5Y) for the price-hero returns strip.
  #
  # One ordered query loads the close history; anchor closes are picked in-memory
  # via binary search so no per-window round-trip.
  class ReturnsStripService
    include Callable

    # 1D is intentionally absent — the price hero's change pill is the
    # canonical "since prior close" signal; the strip starts at 1W so the
    # two surfaces don't compete or disagree.
    WINDOWS = [
      { label: "1W",  anchor: ->(today) { today - 7 } },
      { label: "1M",  anchor: ->(today) { today - 30 } },
      { label: "3M",  anchor: ->(today) { today - 91 } },
      { label: "YTD", anchor: ->(today) { Date.new(today.year, 1, 1) } },
      { label: "1Y",  anchor: ->(today) { today - 365 } },
      { label: "3Y",  anchor: ->(today) { today - 1095 } },
      { label: "5Y",  anchor: ->(today) { today - 1826 } }
    ].freeze

    def initialize(asset:, today: Date.current)
      @asset = asset
      @today = today
    end

    def call
      history = ordered_history
      return nil if history.empty?

      latest = history.last
      WINDOWS.map { |window| build_cell(window, history, latest) }
    end

    private

    def ordered_history
      @ordered_history ||= @asset.asset_values.order(date: :asc).pluck(:date, :close)
    end

    def build_cell(window, history, latest)
      anchor_date  = window[:anchor].call(@today)
      anchor_close = close_on_or_before(history, anchor_date)

      return { label: window[:label], value: nil, available: false } if anchor_close.nil?

      change = ((latest.last - anchor_close) / anchor_close.to_f) * 100
      { label: window[:label], value: change, available: true }
    end

    # Binary search the (date, close) tuples for the latest close on or before target.
    # Returns nil when target precedes the first known date.
    def close_on_or_before(history, target)
      lo = 0
      hi = history.size - 1
      best = nil
      while lo <= hi
        mid = (lo + hi) / 2
        date, close = history[mid]
        if date <= target
          best = close
          lo = mid + 1
        else
          hi = mid - 1
        end
      end
      best
    end
  end
end
