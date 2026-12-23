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

  def publish(*quotes, asked: quotes.map(&:symbol)) = LiveQuotes::Board.write(quotes, asked: asked)
end
