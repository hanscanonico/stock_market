# frozen_string_literal: true

# Two tests on SPY, which closed near 100 every day through December 22, 2026: one in cash, one that holds it.
# At 120 the breakout buys and the RSI is above 70; at 101 neither trades.
RSpec.shared_context "with signals of the day" do
  include ActiveSupport::Testing::TimeHelpers

  let(:last_close) { Date.new(2026, 12, 22) }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    steady_stock("SPY")
    store("breakout", "SPY")
    store("rsi_30_70", "SPY", { "2026-12-01" => "buy" })
  end

  def steady_stock(symbol, type: :stock)
    stock = create(type, symbol: symbol, currency: "USD")
    seed_asset_values(stock, Array.new(60) { |i| last_close - 59 + i }) { |_date, i| { close: 100.0 + ((-1.0)**i) } }
    stock.refresh_price_cache!
  end

  def store(key, symbol, sides = {}, **fields)
    create(:arena_backtest, :example, example_key: key, example_symbol: symbol, sides: sides, data_through: last_close, **fields)
  end

  def price_of(symbol, price, **) = publish(live_quote(symbol, price: price, previous_close: 99.0, **))
end
