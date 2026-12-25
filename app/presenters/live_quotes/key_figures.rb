# frozen_string_literal: true

module LiveQuotes
  # The figures of an asset's last session: the one its price belongs to, in progress or not.
  class KeyFigures
    delegate :asset, :moving?, to: :@live

    # Without a +quote+, or once its session is stored, they are those of the last bar.
    def initialize(live, quote: nil)
      @live = live
      @quote = quote
    end

    def any? = [previous_close, day_range, volume, year_range].any?
    def date = @quote ? @live.date : last_bar&.date
    def price = @quote ? @live.price : last_bar&.close
    # Once the session is stored, adjusted for the dividends since.
    def previous_close = @quote ? @quote.previous_close : bars.second&.close
    # A quote doesn't say where its session opened.
    def open = (last_bar&.open unless @quote)

    def day_range
      return quoted_range if @quote

      [last_bar.low, last_bar.high] if last_bar&.low&.positive?
    end

    # Of shares alone: a coin's covers 24 hours at any time, and a future's one contract.
    def volume
      return unless asset.traded_by_ticker?

      shares = @quote ? @quote.volume : last_bar&.volume
      shares if shares&.positive?
    end

    def volume_share
      return unless volume && comparable?

      average = Assets::AverageVolumeService.call(asset: asset, before: date)
      volume * 100.0 / average if average&.positive?
    end

    def year_range = (@live.year_range if comparable?)

    private

    # On the day of a split, the closes and volumes before it still count the old shares.
    def comparable? = @quote.nil? || @live.ahead_of_closes?

    # The source starts a currency's low and high over at 22:00 UTC, two hours before the end of its session.
    def quoted_range
      [@quote.low, @quote.high, *@live.day_chart&.prices].minmax if @quote.low&.positive? && @quote.high
    end

    # Up to the day of the price: a new bar is stored a moment before the price follows it.
    def bars = @bars ||= asset.asset_values.on_or_before(asset.current_price_date).recent.limit(2).bars
    def last_bar = bars.first
  end
end
