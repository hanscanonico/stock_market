# frozen_string_literal: true

module LiveQuotes
  # The whole US market's movers of a session, under :gainers, :losers and :most_traded.
  MarketMovers = Data.define(:lists, :trading, :fetched_at) do
    def symbols = movers.map(&:symbol)
    def at = movers.map(&:at).max
    def local_time = at.in_time_zone(MarketMovers::ZONE)

    def status(now)
      return :closed unless trading

      at < now - Quote::LIVE_WITHIN ? :delayed : :live
    end

    def stale?(now) = fetched_at < now - (trading ? MarketMovers::FRESH_FOR : Quote::CLOSED_FRESH_FOR)

    private

    def movers = lists.values.flatten
  end

  MarketMovers::Mover = Data.define(:symbol, :name, :price, :change_percent, :volume, :at)
  MarketMovers::ZONE = "America/New_York"
  # They cost the source three requests each time.
  MarketMovers::FRESH_FOR = 50.seconds
end
