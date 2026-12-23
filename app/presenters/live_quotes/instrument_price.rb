# frozen_string_literal: true

module LiveQuotes
  # The newest price of an asset, live or its last daily close, and when a page should ask for it again.
  class InstrumentPrice
    # Seconds. A quote just asked for is ready within two.
    WHEN_AWAITED = 2
    WHILE_TRADING = 15
    WITHOUT_A_QUOTE = 60
    WHEN_CLOSED = 300

    attr_reader :asset

    delegate :local_time, :zone, to: :@quote

    def self.build(asset:) = new(asset: asset, quote: Board.read([asset.symbol])[asset.symbol])

    def initialize(asset:, quote:)
      @asset = asset
      @quote = quote
      @now = Time.current
    end

    # Once the nightly sync has stored the session, the daily close says as much.
    def quoted? = @quote.present? && (asset.current_price_date.nil? || local_time.to_date > asset.current_price_date)

    def price = quoted? ? @quote.price : asset.current_price
    def status = quoted? ? @quote.status(@now) : :daily
    def moving? = %i[live delayed].include?(status)
    def date = quoted? ? local_time.to_date : asset.current_price_date

    def change
      return @change if defined?(@change)

      @change = quoted? ? @quote.change(points: asset.rate?).round(2) : asset.daily_change
    end

    def stale? = @quote.nil? || @quote.stale?(@now)

    def next_update = Board.awaited?(asset.symbol) ? WHEN_AWAITED : pace

    def pace
      return WITHOUT_A_QUOTE if @quote.nil?

      @quote.trading?(@now) ? WHILE_TRADING : until_the_opening
    end

    private

    def until_the_opening
      wait = (@quote.opens_at - @now).ceil
      wait.positive? ? wait.clamp(WHEN_AWAITED, WHEN_CLOSED) : WHEN_CLOSED
    end
  end
end
