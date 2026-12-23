# frozen_string_literal: true

module LiveQuotes
  # The whole market's movers, from the opening until the nightly sync has stored the session.
  class TodaysMovers
    # Seconds
    WHILE_TRADING = 60

    delegate :lists, :local_time, to: :@movers

    def initialize(last_session:)
      @last_session = last_session
      @movers = MoversBoard.read
      @now = Time.current
    end

    def shown? = @movers.present? && newer?(local_time.to_date)

    # Room is kept for movers on their way, so that they don't push the page down.
    def expected? = @movers.nil? && Board.enabled? && !Board.paused? && session_under_way?

    def status = @movers.status(@now)
    def stale? = @movers.nil? || @movers.stale?(@now)
    def page?(mover) = symbols_with_a_page.include?(mover.symbol)

    def next_update
      return InstrumentPrice::WHEN_AWAITED if MoversBoard.awaited? || answered_meanwhile?

      @movers.nil? || @movers.trading ? WHILE_TRADING : InstrumentPrice::WHEN_CLOSED
    end

    private

    def answered_meanwhile? = stale? && MoversBoard.read != @movers

    def symbols_with_a_page
      @symbols_with_a_page ||= Asset.where(symbol: @movers.symbols).pluck(:symbol).to_set
    end

    def newer?(date) = @last_session.nil? || date > @last_session

    def session_under_way?
      local = @now.in_time_zone(MarketMovers::ZONE)
      newer?(local.to_date) && local.on_weekday? && local >= local.change(hour: 9, min: 30)
    end
  end
end
