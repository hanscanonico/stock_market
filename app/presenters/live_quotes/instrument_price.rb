# frozen_string_literal: true

module LiveQuotes
  # The price at the top of an instrument page, and when the page should ask for it again.
  class InstrumentPrice
    # Seconds. A quote just asked for is ready within two.
    WHEN_AWAITED = 2
    WHILE_TRADING = 15
    WITHOUT_A_QUOTE = 60
    WHEN_CLOSED = 300

    attr_reader :asset

    delegate :price, :local_time, :zone, to: :@quote

    def self.build(asset:) = new(asset: asset)

    def initialize(asset:)
      @asset = asset
      @now = Time.current
      @quote = Board.read([asset.symbol])[asset.symbol] if Board.enabled?
    end

    # Once the nightly sync has stored the session, the daily close says as much.
    def shown? = @quote.present? && (asset.current_price_date.nil? || local_time.to_date > asset.current_price_date)

    def stale? = @quote.nil? || @quote.stale?(@now)
    def status = @quote.status(@now)
    def change = @quote.change(points: asset.rate?).round(2)

    def next_update
      return WHEN_AWAITED if Board.awaited?(asset.symbol)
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
