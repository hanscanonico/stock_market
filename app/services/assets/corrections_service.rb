# frozen_string_literal: true

module Assets
  # Every fall of 10% from a high: how deep it went, and when the index was back at that high.
  class CorrectionsService
    include Callable
    include ArticleDataQueries
    include ClosesAhead
    include FallsFromHighs

    ENTRY = 0.9

    Correction = Data.define(:high_on, :entered_on, :low_on, :depth, :over, :back_on, :year_after) do
      def days_to_high = back_on && (back_on - high_on).to_i
    end
    High = Data.define(:date, :close)
    # +high+ is that of the fall under way, or else the highest close since the last fall. A close at +turn_at+ would
    # end that fall, or start a new one.
    Result = Data.define(:first_date, :last_date, :last_close, :corrections, :high, :turn_at, :usual_rise_share)

    # +since+ must fall outside a fall of 10%, or the first one found starts from too low a high.
    def initialize(symbol:, since:)
      @symbol = symbol
      @since = since
    end

    def call
      asset = find_assets([@symbol]).first
      cached("corrections", [asset], @symbol, @since) { compute(asset) } if asset
    end

    private

    def compute(asset)
      @dates, @closes = closes_since_last_hole(asset, from: @since).transpose
      found = @dates ? falls(to: ENTRY) : []
      return if found.empty?

      high = last_high(found.last)
      Result.new(first_date: @dates.first, last_date: @dates.last, last_close: @closes.last,
                 corrections: found.map { |fall| correction(fall) }, usual_rise_share: usual_rise_share,
                 high: High.new(date: @dates[high], close: @closes[high]), turn_at: turn_at(found.last, @closes[high]))
    end

    def turn_at(fall, high)
      fall.over ? high * ENTRY : [@closes[fall.low] * REBOUND, high].min
    end

    def correction(fall)
      back = (fall.low...@closes.size).find { |index| @closes[index] >= @closes[fall.high] }
      Correction.new(high_on: @dates[fall.high], entered_on: @dates[fall.entry], low_on: @dates[fall.low],
                     depth: change(fall.high, fall.low), over: fall.over.present?, back_on: back && @dates[back],
                     year_after: change_after(fall.entry, 12))
    end

    def last_high(fall)
      fall.over ? (fall.over...@closes.size).max_by { |index| @closes[index] } : fall.high
    end

    def usual_rise_share
      changes = @dates.each_index.filter_map { |index| change_after(index, 12) }
      changes.count(&:positive?) * 100.0 / changes.size if changes.any?
    end
  end
end
