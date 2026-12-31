# frozen_string_literal: true

module Comparisons
  # The sessions two assets both have a close for, and what each returned between two of them.
  class SharedSessions
    LONGEST_BREAK_DAYS = 10

    # +gap+ says why both changes are nil: :start, :end, or the range of days without a shared session.
    Window = Data.define(:label, :year, :from, :changes, :gap)

    def initialize(assets, today: Date.current)
      @assets = assets
      @today = today
    end

    # The closes of each asset, by date.
    def histories
      @histories ||= @assets.map do |asset|
        newest ? asset.asset_values.where(date: history_start..newest).order(:date).pluck(:date, :close).to_h : {}
      end
    end

    def dates = @dates ||= histories.map(&:keys).reduce(:&)
    def end_date = dates.last
    def first_date = shared_dates.order(:date).pick(:date)
    def stale? = newest < @today - Asset::STALE_AFTER_DAYS

    def windows
      @windows ||= Assets::ReturnsStripService::WINDOWS.map do |window|
        anchor = Assets::ReturnsStripService.start_of(window, today: anchor_base, session: end_date)
        gap = gap(anchor)
        from = (dates[next_index(anchor) - 1] unless gap)
        year = Assets::ReturnsStripService.finished_year(window, today: @today, session: end_date)
        Window.new(label: window[:label], year: year, from: from, changes: changes(histories, from), gap: gap)
      end
    end

    # The cells of ReturnsStripService, with the changes of both in place of one value.
    def returns_strip(points: false, currency: nil)
      closes = currency ? converted_closes(currency) : histories
      windows.map do |window|
        changes = changes(closes, window.from, points: points)
        { key: window.label.downcase, label: window.label, year: window.year, from: window.from, until: end_date,
          changes: changes, available: changes.all? }
      end
    end

    private

    def changes(closes, from, points: false)
      closes.map do |history|
        first, last = history.values_at(from, end_date)
        next unless first && last

        move = PriceChange.new(first_price: first, last_price: last)
        points ? move.points : move.percent_change
      end
    end

    # Ten years of closes choose the days of the strip: only those are worth a conversion.
    def converted_closes(currency)
      days = [*windows.filter_map(&:from), end_date]
      @assets.zip(histories).map do |asset, history|
        next history if asset.rate?

        Currencies::ConverterService.call(
          asset_values: asset.asset_values.where(date: days).order(:date).bars,
          source_currency: asset.currency, target_currency: currency
        ).to_h { |bar| [bar.date, bar.close] }
      end
    end

    # The oldest window starts at the last shared session at or before its anchor, which a hole can put years earlier.
    def history_start
      oldest_anchor = Assets::ReturnsStripService::WINDOWS.map { |window| window[:anchor].call(anchor_base) }.min
      last_of(shared_dates.where(date: ..oldest_anchor)) || oldest_anchor
    end

    def newest = @newest ||= last_of(shared_dates)

    # MAX would read both histories to the end.
    def last_of(dates) = dates.order(date: :desc).pick(:date)

    def shared_dates
      first, second = @assets
      first.asset_values.joins("JOIN asset_values partner ON partner.date = asset_values.date")
           .where(partner: { asset_id: second.id })
    end

    # Like the instrument page, periods count back from today, unless an asset is gone or the shared session too old.
    def anchor_base = stale? || @assets.any? { it.retired?(on: @today) } ? newest : @today

    def gap(anchor)
      return :end if anchor >= end_date
      return :start if next_index(anchor).zero?

      before, after = dates[next_index(anchor) - 1, 2]
      (before..after) if before < anchor && after - before > LONGEST_BREAK_DAYS
    end

    def next_index(anchor) = dates.bsearch_index { |date| date > anchor }
  end
end
