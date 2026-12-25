# frozen_string_literal: true

module LiveQuotes
  # The whole market's movers, from the opening until the nightly sync has stored the session.
  class TodaysMovers
    # Seconds
    WHILE_TRADING = 60
    AWAITED_LISTS = { gainers: nil, losers: nil, most_traded: nil }.freeze

    delegate :local_time, :fetched_at, to: :@movers

    def initialize(last_session:)
      @last_session = last_session
      @movers = MoversBoard.read
      @now = Time.current
    end

    def shown? = @movers.present? && @movers.any? && newer?(local_time.to_date)

    # The outline of movers on their way keeps their room, so that they don't push the page down.
    def expected? = @movers.nil? && wanted? && Board.enabled? && !Board.paused?

    def lists = @movers ? @movers.lists : AWAITED_LISTS
    def status = @movers.status(@now)
    def still_trading? = !@movers.closed?
    def new_york = NewYorkSession.current_or_next(@now)

    # Nothing is asked for a session that our own closes cover.
    def wanted? = newer?(latest_session)

    def stale? = wanted? && (@movers.nil? || @movers.stale?(@now))
    def page?(mover) = symbols_with_a_page.include?(mover.symbol)

    def next_update
      return InstrumentPrice::WHEN_AWAITED if MoversBoard.awaited? || answered_meanwhile?

      wanted? && !@movers&.closed? ? WHILE_TRADING : InstrumentPrice::WHEN_CLOSED
    end

    private

    def answered_meanwhile? = stale? && MoversBoard.read != @movers

    def symbols_with_a_page
      @symbols_with_a_page ||= Asset.where(symbol: @movers.symbols).pluck(:symbol).to_set
    end

    def newer?(date) = @last_session.nil? || date > @last_session

    # The day of the last opening.
    def latest_session
      day = (@now.in_time_zone(MarketMovers::ZONE) - MarketMovers::OPENING).to_date
      day -= 1 until NewYorkSession.trading_day?(day)
      day
    end
  end
end
