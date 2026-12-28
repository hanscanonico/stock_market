# frozen_string_literal: true

module LiveQuotes
  # The newest price of an asset, live or its last daily close, and when a page should ask for it again.
  class InstrumentPrice
    # Seconds. Four quotes in five are there one second after they were asked for.
    WHEN_AWAITED = 1
    WHILE_TRADING = 15
    WHILE_EXTENDED = 60
    WITHOUT_A_QUOTE = 60
    WHEN_CLOSED = 300
    # Between a share's last close here and the source's previous one: our closes only learn of a split at night.
    SAME_SCALE = 0.85..1.15
    # The source's previous close of a share or an index is within 0.1% of the one we stored.
    SAME_CLOSE = 0.999..1.001

    attr_reader :asset, :period

    delegate :local_time, :zone, :closes_at, to: :@quote

    # +period+ is that of the chart, :day or :week.
    def self.build(asset:, period: :day)
      new(asset: asset, quote: Board.read([asset.symbol])[asset.symbol], period: period, extended_hours: true)
    end

    # Only a page that shows the price outside the session needs it every minute: +extended_hours+.
    def initialize(asset:, quote:, period: :day, extended_hours: false)
      @asset = asset
      @quote = quote
      @period = period
      @extended_hours = extended_hours
      @week = WeekBoard.read(asset.symbol) if period == :week
      @now = Time.current
    end

    # The same price, with what it already worked out, for a reader who chose +currency+ (nil if none).
    def in(currency) = dup.tap { |price| price.chosen_currency = currency }

    # Once the nightly sync has stored the session, the daily close says as much.
    def quoted? = @quote.present? && (asset.current_price_date.nil? || @quote.session_date > asset.current_price_date)

    def without_quote? = @quote.nil?

    # A symbol that is no longer quoted is never asked for, so nothing would end the wait.
    def quote_awaited? = without_quote? && !asset.retired?

    def price = quoted? ? @quote.price : asset.current_price
    def status = quoted? ? @quote.status(@now) : :daily
    def moving? = %i[live delayed].include?(status)

    # The trades around the session count, where the page shows them.
    def still_trading? = moving? || (@extended_hours && @quote.present? && @quote.extended_trading?(@now))
    def today? = @quote.present? && traded_on == @now.in_time_zone(zone).to_date
    def closes_within?(time) = moving? && @quote.closes_at.between?(@now, @now + time)

    # The day whose close the price counts in: Monday for a Sunday evening's trade of a currency or a future.
    def date = quoted? ? @quote.session_date : asset.current_price_date
    def traded_on = quoted? ? local_time.to_date : date
    def closed_on = (date unless moving?)

    # On Sunday evenings the source still draws a currency's Friday, and counts its change from the close before.
    def still_on_friday? = asset.category == "foreign_exchange" && traded_on != date

    def converted
      return @converted if defined?(@converted)

      @converted = ConvertedPrice.for(self, chosen: @chosen_currency)
    end

    def returns_strip
      @returns_strip ||= Assets::ReturnsStripService.call(
        asset: asset, newest: ([date, price] if ahead_of_closes?), close_before: close_before
      )
    end

    def year_range
      return @year_range if defined?(@year_range)

      @year_range = Assets::YearRange.for(asset, price: (price if ahead_of_closes?))
    end

    def ahead_of_closes? = quoted? && asset.current_price.present? && !split_today?

    # Its date and price, on the scale of our closes.
    def newest_close = ahead_of_closes? ? [date, price] : [asset.current_price_date, asset.current_price]

    # Today's bar if it ended at the current price. Nil during the night, until the close of the day before is known.
    def day_in_progress
      return unless next_after_closes? || close_before

      low, high = low_and_high
      Assets::Value.bar_ending_at(price, on: date, low: low, high: high, close_before: close_before)
    end

    # That of a coin's day before, which the source leaves out of its daily closes for ten hours. Nil once stored.
    def close_before
      return unless asset.category == "crypto" && ahead_of_closes? && asset.current_price_date.to_date == date - 2

      @quote.previous_close if day_settled?
    end

    # Unrounded, as our tables count the day once its close is stored.
    def change_in_progress = (@quote.change if next_after_closes?)

    def change
      return @change if defined?(@change)

      @change = quoted? ? @quote.change(points: asset.rate?).round(2) : asset.daily_change
    end

    def change_amount = (price - key_figures.previous_close if price && key_figures.previous_close)
    def key_figures = @key_figures ||= KeyFigures.new(self, quote: (@quote if quoted?))

    # Only if our closes miss no day since. Those of currencies and futures end at other hours than the source's day.
    def largest_since
      return @largest_since if defined?(@largest_since)

      @largest_since = (Assets::LargestMoveSinceService.call(asset: asset, change: change, on: date) if day_compared?)
    end

    def day_chart
      return @day_chart if defined?(@day_chart)

      @day_chart = (drawable(DayChart.new(charted_quote, change: change || 0)) if same_session?)
    end

    def week_chart = (drawable(WeekChart.new(@quote, @week, points: asset.rate?)) if @quote && @week)
    def chart = @chart ||= period == :week ? week_chart : day_chart

    # Room is kept for a chart on its way, so that it doesn't push the page down.
    def chart_expected?
      return false if chart || asset.retired?
      return true if period == :week

      @quote&.drawn_at.nil? ? Board.expected?(asset.symbol) : @quote.just_opened?(@now) && !still_on_friday?
    end

    # Those of the session, once they can't be the last one's any more. The source starts those of currencies, futures
    # and rates at other hours.
    def low_and_high
      return unless ahead_of_closes? && asset.day_is_session? && day_settled?

      [@quote.low, @quote.high] if @quote.low&.positive? && @quote.high
    end

    def opened_after?(time) = quoted? && @quote.opens_at > time

    # The last trade before the opening or after the close, if the session hasn't had a price since.
    def extended
      hours = @quote.extended if @extended_hours && same_session?
      hours if hours&.at && hours.at > @quote.at
    end

    # For lists, which don't date it: on another day, or once it may have moved, the date of the close says more.
    def extended_today
      return if extended.nil? || @quote.extended_outdated?(@now)

      extended if [extended.at, @now].map { it.in_time_zone(zone).to_date }.uniq.one?
    end

    def exchange_session = ExchangeSession.exchange_of(asset, @quote&.zone)&.current_or_next(@now)

    def extended_change = (((extended.price / (extended.base || @quote.price)) - 1) * 100).round(2)

    # Never for a symbol that is no longer quoted, so that no page asks for it.
    def stale?
      return false if asset.retired?

      @quote.nil? || @quote.stale?(@now) || (@extended_hours && @quote.extended_stale?(@now))
    end

    def fetched_at = @quote&.fetched_at

    # Nil for a last close, even with its quote at hand, or an open page would colour the night's move at the opening.
    def price_fetched_at = (fetched_at if quoted?)

    def fetched_within?(time) = @quote.present? && fetched_at > @now - time

    def undrawn? = !asset.retired? && (@quote.nil? || @quote.undrawn?(@now))
    def week_awaited? = period == :week && WeekBoard.awaited?(asset.symbol)

    # An empty chart explains itself once the source has answered.
    def chart_missing? = chart.nil? && (period == :week ? !week_awaited? : @quote&.drawn_at.present?)

    # A quote that came since this one was read is awaited too.
    def next_update = (stale? || undrawn? || week_awaited?) && Board.expected?(asset.symbol) ? WHEN_AWAITED : pace

    def pace
      return WITHOUT_A_QUOTE if @quote.nil?
      return WHILE_TRADING if @quote.trading?(@now)

      until_the_opening.clamp(..(@extended_hours && @quote.extended_trading?(@now) ? WHILE_EXTENDED : WHEN_CLOSED))
    end

    protected

    attr_writer :chosen_currency

    private

    # Once the close is stored, the change is that of closes adjusted for dividends, unlike the source's previous one.
    def charted_quote
      return @quote if change.nil? || !asset.traded_by_ticker?

      @quote.with(previous_close: @quote.price / (1 + (change / 100.0)))
    end

    def day_compared?
      return false unless asset.day_is_session?

      quoted? ? next_after_closes? : date.present? && date >= Asset.stale_cutoff
    end

    def next_after_closes? = ahead_of_closes? && day_before_stored?

    # Whether the source has started its figures of the day over.
    def day_settled? = @quote.at >= @quote.opens_at + Quote::RANGE_LATE_BY

    def drawable(chart) = (chart if chart.drawable?)

    def split_today?
      asset.traded_by_ticker? && !SAME_SCALE.cover?(@quote.previous_close / asset.current_price)
    end

    # The calendar doesn't know the holidays, after which the last close we stored is still the source's previous one.
    def day_before_stored?
      return false if asset.current_price_date.nil?

      asset.current_price_date.to_date >= Asset.last_session_date(asset.category, on: date) ||
        (asset.traded_on_an_exchange? && SAME_CLOSE.cover?(@quote.previous_close / asset.current_price))
    end

    # The daily close takes over from the price once it is stored, and its session's chart stays.
    def same_session? = quoted? || (@quote.present? && @quote.session_date == asset.current_price_date)

    def until_the_opening
      wait = (@quote.opens_at - @now).ceil
      wait.positive? ? wait.clamp(WHEN_AWAITED, WHEN_CLOSED) : WHEN_CLOSED
    end
  end
end
