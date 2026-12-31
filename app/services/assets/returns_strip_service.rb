# frozen_string_literal: true

module Assets
  # One query for all the periods. The close each starts from is then found by binary search.
  class ReturnsStripService
    include Callable

    # No 1D: the price hero's change pill is the canonical "since prior close" figure.
    WINDOWS = [
      { label: "1W",  anchor: ->(today) { today - 7 } },
      { label: "1M",  anchor: ->(today) { today.months_ago(1) } },
      { label: "3M",  anchor: ->(today) { today.months_ago(3) } },
      { label: "6M",  anchor: ->(today) { today.months_ago(6) } },
      # Not January 1, a day that crypto trades: a year counts from the last close of the one before.
      { label: "YTD", anchor: ->(today) { today.prev_year.end_of_year } },
      { label: "1Y",  anchor: ->(today) { today.years_ago(1) } },
      { label: "3Y",  anchor: ->(today) { today.years_ago(3) } },
      { label: "5Y",  anchor: ->(today) { today.years_ago(5) } },
      { label: "10Y", anchor: ->(today) { today.years_ago(10) } }
    ].freeze

    # The last day with a close on or before each start, and the newest.
    COMPARED_SQL = <<~SQL.squish
      date IN (SELECT (SELECT MAX(date) FROM asset_values WHERE asset_id = :asset_id AND date <= start)
               FROM unnest(ARRAY[:starts]::date[] || 'infinity'::date) AS start)
    SQL

    # In the first days of January the newest session is still last year's, and so is the year to date.
    def self.start_of(window, today:, session:)
      follows_session = window[:label] == "YTD" && session >= today - Asset::STALE_AFTER_DAYS
      window[:anchor].call(follows_session ? session : today)
    end

    # A year to date that ends in an earlier year covers that one, so the pages name it instead.
    def self.finished_year(window, today:, session:)
      session.year if window[:label] == "YTD" && session.year < today.year
    end

    # +newest+ is the date and price of a session whose close isn't stored yet, +close_before+ that of the day before
    # if it isn't either.
    def initialize(asset:, source_currency: nil, target_currency: nil, newest: nil, close_before: nil,
                   today: Date.current)
      @asset = asset
      @newest = newest
      @close_before = close_before
      @source_currency = source_currency || asset.currency
      @target_currency = target_currency || @source_currency
      @today = today
      @counted_from = (asset.current_price_date if asset.retired?(on: today)) || today
    end

    def call
      history = ordered_history
      return nil if history.empty?

      last_stored = history.last.first
      history.concat(unstored.select { |date, _close| date > last_stored })
      latest = history.last
      WINDOWS.map { |window| build_cell(window, history, latest) }
    end

    private

    def unstored
      day_before = [@newest.first.yesterday, @close_before] if @close_before
      [day_before, @newest].compact
    end

    def ordered_history
      return compared_closes if @source_currency == @target_currency

      Currencies::ConverterService.call(
        asset_values: values_since_first_start, source_currency: @source_currency, target_currency: @target_currency
      ).map { |v| [v.date, v.close] }
    end

    # An open page asks every 15 seconds. In the first days of January, the newest session may still be last year's.
    def compared_closes
      starts = [@counted_from, @counted_from - Asset::STALE_AFTER_DAYS].product(WINDOWS).map do |session, window|
        self.class.start_of(window, today: @counted_from, session: session)
      end
      @asset.asset_values.where(COMPARED_SQL, asset_id: @asset.id, starts: starts.uniq)
            .order(:date).pluck(:date, :close)
    end

    # All of them: a day without an exchange rate leaves its place to the last one that has it.
    def values_since_first_start
      earliest = WINDOWS.map { |window| window[:anchor].call(@counted_from) }.min
      first_needed = @asset.asset_values.where(date: ..earliest).maximum(:date) || earliest
      @asset.asset_values.where(date: first_needed..).order(date: :asc)
    end

    def build_cell(window, history, latest)
      start = self.class.start_of(window, today: @counted_from, session: latest.first)
      from, first_close = bar_with_a_later_one(history, start)

      cell = { key: window[:label].downcase, label: window[:label], until: latest.first }
      return { **cell, value: nil, available: false } if from.nil?

      change = ((latest.last - first_close) / first_close.to_f) * 100
      { **cell, from: from, year: self.class.finished_year(window, today: @today, session: latest.first),
                value: change, available: true,
                difference: PriceChange.new(first_price: first_close, last_price: latest.last).points }
    end

    # Nil on the last bar: its return would be a false 0% for an asset that stopped trading.
    def bar_with_a_later_one(history, target)
      next_index = history.bsearch_index { |(date, _close)| date > target }
      history[next_index - 1] if next_index&.positive?
    end
  end
end
