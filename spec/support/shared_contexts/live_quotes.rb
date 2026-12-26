# frozen_string_literal: true

# The test cache keeps nothing, and quotes live nowhere else.
RSpec.shared_context "with live quotes" do
  before do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    Flipper.enable(:live_quotes)
  end

  def live_quote(symbol, at: Time.current, points: [], drawn_at: Time.current, **attributes)
    LiveQuotes::Quote.new(symbol: symbol, price: 110.0, previous_close: 100.0, at: at, zone: "America/New_York",
                          opens_at: 1.hour.ago, closes_at: 1.hour.from_now, fetched_at: Time.current, points: points, drawn_at: drawn_at, **attributes)
  end

  # The last price in New York on December 23.
  def closing_quote(symbol, **attributes)
    live_quote(symbol, at: Time.utc(2026, 12, 23, 21), opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 21), **attributes)
  end

  # The last trade in New York before the opening or after the close of December 23.
  def extended_hours(session = nil, **trade)
    LiveQuotes::ExtendedHours.new(opens_at: Time.utc(2026, 12, 23, 9), closes_at: Time.utc(2026, 12, 24, 1), session: session, **trade)
  end

  def market_mover(symbol, at: Time.current, **attributes)
    LiveQuotes::MarketMovers::Mover.new(symbol: symbol, name: "#{symbol} Inc.", price: 10.0, change_percent: 5.0,
                                        volume: 6_000_000, at: at, **attributes)
  end

  def market_movers(gainers: [], losers: [], most_traded: [], trading: true)
    LiveQuotes::MarketMovers.new(lists: { gainers: gainers, losers: losers, most_traded: most_traded },
                                 trading: trading, fetched_at: Time.current)
  end

  def live_week(symbol, points) = LiveQuotes::Week.new(symbol: symbol, points: points, fetched_at: Time.current)

  def publish(*quotes, asked: quotes.map(&:symbol)) = LiveQuotes::Board.write(quotes, asked: asked)

  # Where the open page asks for its prices, with what the headers of its lists say of them.
  def followed_address(id = "live_list")
    list = response.parsed_body.at_css("##{id}") or return
    shared = list.css("[data-live-quotes-target=shared]").to_h { |header| [header["id"], header["value"].to_s] }
    address = list["data-live-quotes-url-value"]
    return address if shared.empty?

    [address, { shared: shared }.to_query].join(address.include?("?") ? "&" : "?")
  end

  # In the header of each list of the page, or of the one in +section+: the state that its prices share.
  def price_headers(section = nil) = response.parsed_body.css("#{section} th.asset-table-price").map { it.text.squish }
end
