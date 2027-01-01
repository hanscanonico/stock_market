# frozen_string_literal: true

module Arena
  # Some assets' stored bars between two days, read once.
  class StoredCloses
    Bar = Data.define(:date, :close, :low, :high, :undo, :split) do
      # Its close, low and high with the later dividends put back, as on its day but for later splits (ADR 0009).
      def quoted
        range = low.positive? && low <= close && close <= high ? [low, high] : [close, close]
        [close, *range].map { it * undo }
      end

      def then_close = close * undo * split
    end

    def initialize(asset_ids:, from:, to:)
      @series = Assets::Value.where(asset_id: asset_ids, date: from..to).where("close > 0").order(:asset_id, :date)
                             .pluck(:asset_id, :date, :close, :low, :high, :dividends, :stock_splits)
                             .group_by(&:first).transform_values { |rows| bars(rows.map { it.drop(1) }) }
    end

    # [date, close] of the newest close on or before +on+, nil without one.
    def last(asset_id, on)
      found = bar(asset_id, on)
      [found.date, found.close] if found
    end

    # The newest bar on or before +on+, nil without one.
    def bar(asset_id, on)
      bars = @series[asset_id] or return
      index = bars.bsearch_index { |found| found.date > on } || bars.size
      bars[index - 1] if index.positive?
    end

    # The newest of the +near+ bars on or before +on+ whose close was +price+ on its day, nil without one.
    def quoted_at(asset_id, on, price, near:)
      bars = @series[asset_id] or return
      stop = bars.bsearch_index { |found| found.date > on } || bars.size
      bars[[stop - near, 0].max...stop].rfind { |found| (found.then_close - price).abs < 0.005 }
    end

    private

    # Walked newest first: the factor undoing the dividends paid after each bar, as QuotedClose does, and the splits'.
    def bars(rows)
      undo = split = 1.0
      paid = 0
      rows.reverse.map do |date, close, low, high, dividend, stock_split|
        undo *= 1 + (paid / (close * undo)) if paid.positive?
        found = Bar.new(date, close.to_f, low.to_f, high.to_f, undo, split)
        paid = dividend.to_f
        split *= stock_split.to_f if stock_split.to_f.positive?
        found
      end.reverse
    end
  end
end
