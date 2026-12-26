# frozen_string_literal: true

module Screeners
  # The assets that have come to match a screen since the last close, among those that were near.
  class NewMatches
    EVERY = 5.minutes
    # What one request holds: each group has its minute, or the round would take the requests of the other lists.
    GROUP = PriceSources::YahooQuotesService::MAX_SYMBOLS
    # Asked for alone until they show that their market's session has started. Several, as one can be halted or unknown.
    PROBES = 10
    WHEN_AWAITED = 3

    # +symbols+ start with the nearest. +order+ sorts the rows, which go by symbol without it.
    def self.build(criteria:, symbols:, &order) = new(criteria, symbols, order)

    def initialize(criteria, symbols, order)
      @criteria = criteria
      @order = order || ->(rows) { rows.sort_by(&:symbol) }
      @symbols = LiveQuotes::Board.enabled? ? symbols : []
      @quotes = LiveQuotes::Board.read(@symbols)
      @now = Time.current
    end

    attr_reader :symbols

    def prices
      @prices ||= Asset.where(symbol: symbols).in_order_of(:symbol, symbols).map do |asset|
        LiveQuotes::InstrumentPrice.new(asset: asset, quote: @quotes[asset.symbol])
      end
    end

    def rows
      @rows ||= @order.call(prices.filter_map { |live| row(live) if values_now.for(live.asset)&.holds })
    end

    # Whether a session has prices that the stored closes don't have yet.
    def started? = started.any?

    def stale_symbols
      asked = due | unsettled(followed.select(&:stale?)) | (probes - started.flatten).select(&:stale?)
      asked.map { |live| live.asset.symbol }
    end

    def next_update
      return if prices.empty?
      return WHEN_AWAITED if LiveQuotes::Board.expected?(*stale_symbols)

      probes.map(&:pace).min.clamp(LiveQuotes::PriceList::WHILE_TRADING..)
    end

    def values_now = @values_now ||= ValuesNow.build(criteria: @criteria, list: self)
    def common_close = LiveQuotes::PriceList.shared_by_most(rows.map { |row| row.live.closed_on })

    private

    # Assets of one kind and one currency trade at the same hours.
    def markets = @markets ||= prices.group_by { |live| [live.asset.assetable_type, live.asset.currency] }.values
    def started = @started ||= markets.select { |market| market.first(PROBES).any?(&:day_in_progress) }
    def probes = markets.flat_map { |market| market.first(PROBES) }

    # One request at most, as a rise of the whole market can bring many matches. The others wait for their group's turn.
    def followed = rows.first(GROUP).map(&:live)

    def row(live)
      ReadyScreenPage::Row.new(symbol: live.asset.symbol, name: live.asset.processed_name,
                               value: values_now.for(live.asset).value, live: live)
    end

    def due
      unsettled(started.flatten.each_slice(GROUP).with_index.flat_map do |group, turn|
        group.select { |live| before?(turn_started_at(turn), live) }
      end)
    end

    # The start of the group's own minute, or five minutes ago outside of it.
    def turn_started_at(turn)
      (@now.to_i / 60) % EVERY.in_minutes == turn ? @now.beginning_of_minute : EVERY.ago
    end

    def before?(time, live) = quote_of(live).nil? || quote_of(live).fetched_at < time
    def unsettled(lives) = lives.reject { |live| quote_of(live)&.settled? }
    def quote_of(live) = @quotes[live.asset.symbol]
  end
end
