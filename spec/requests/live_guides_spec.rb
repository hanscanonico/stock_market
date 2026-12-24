# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The latest figures in the guides" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  def follow(type, symbol, name, close, currency: "USD")
    asset = create(type, symbol: symbol, name: name, currency: currency)
    seed_asset_values(asset, [Date.new(2025, 12, 22), Date.new(2026, 12, 22)]) { |_date, i| { close: close + i } }
    asset.refresh_price_cache!
  end

  def table = response.parsed_body.at_css("#live_snapshot")
  def latest = table.css("tbody tr").map { |row| row.at_css("td").text.squish }
  def followed = table["data-live-quotes-url-value"]

  def ask(path)
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.css("turbo-stream").to_h { |stream| [stream["target"], stream.at_css("template").text.squish] }
  end

  describe "the guide to the VIX" do
    before do
      follow(:index, "^VIX", "CBOE Volatility Index", 14.4)
      follow(:index, "^GSPC", "S&P 500", 7377.5)
    end

    it "gives the level of the moment beside the closes of the year", :aggregate_failures do
      publish(live_quote("^VIX", price: 23.756, at: 16.minutes.ago), live_quote("^GSPC", price: 7101.2))
      get "/articles/vix-volatility-index"

      expect(latest).to eq(["23.76 Delayed", "7,101.20 Live"])
      expect(table.css("tbody tr").first.css("td").map { |cell| cell.text.squish }.last(2)).to eq(["14.40", "14.40 – 15.40"])
      expect(table.at_css("figcaption").text.squish)
        .to eq("The latest figures follow the markets while they are open. The others are daily closes as of December 22, 2026.")
    end

    it "asks for new ones in the language and the format of the guide", :aggregate_failures do
      publish(live_quote("^VIX", price: 23.756), live_quote("^GSPC", price: 7101.2))
      get "/fr/articles/indice-vix-volatilite"
      expect(latest).to eq(["23,76 En direct", "7 101,20 En direct"])

      publish(live_quote("^VIX", price: 24.5), live_quote("^GSPC", price: 7090.0))
      expect(ask(followed)).to eq("live_snapshot_asset_#{Asset.find_by_symbol('^VIX').id}" => "24,50 En direct",
                                  "live_snapshot_asset_#{Asset.find_by_symbol('^GSPC').id}" => "7 090,00 En direct")
      expect(response.headers["X-Next-Update"]).to eq("30")
    end

    it "gives the latest close, with its date, until a price is known", :aggregate_failures do
      get "/articles/vix-volatility-index"

      expect(latest).to eq(["15.40 Close Dec 22", "7,378.50 Close Dec 22"])
      ask(followed)
      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(contain_exactly("^VIX", "^GSPC"), day: false)
    end

    it "says that every figure is a daily close without live prices", :aggregate_failures do
      Flipper.disable(:live_quotes)
      get "/articles/vix-volatility-index"
      figure = response.parsed_body.css("figure").find { |box| box.text.include?("52-week range") }

      expect(figure["data-controller"]).to be_nil
      expect(figure.text.squish).to include("15.40 Close Dec 22").and end_with("Daily closes as of December 22, 2026.")
    end
  end

  it "writes yields, currencies and shares each in their own way", :aggregate_failures do
    follow(:interest_rate, "^TNX", "US 10 Year Treasury", 4.0)
    follow(:foreign_exchange, "USDJPY=X", "USD/JPY", 160.0, currency: "JPY")
    follow(:foreign_exchange, "EURUSD=X", "EUR/USD", 1.0)
    follow(:stock, "AAPL", "Apple Inc.", 340.0)
    publish(live_quote("^TNX", price: 5.034), live_quote("USDJPY=X", price: 161.862), live_quote("EURUSD=X", price: 1.07104), live_quote("AAPL", price: 343.5))

    expect(ask("/live-snapshot?symbols=%5ETNX,USDJPY%3DX,EURUSD%3DX,AAPL").values)
      .to contain_exactly("5.03% Live", "161.86 Live", "1.0710 Live", "$343.50 Live")
  end

  it "leaves the futures of an index out while New York is closed" do
    follow(:index, "^GSPC", "S&P 500", 7377.5)
    closing = Time.utc(2026, 12, 23, 21)
    travel_to(closing + 2.hours)
    publish(live_quote("^GSPC", price: 7395.0, at: closing, opens_at: closing - 6.5.hours, closes_at: closing,
                                extended: extended_hours(:futures, price: 7430.0, at: 1.minute.ago)))

    expect(ask("/live-snapshot?symbols=%5EGSPC").values).to eq(["7,395.00 Close Dec 23"])
  end

  it "stays with the close outside trading hours, as the figures beside it" do
    follow(:stock, "AAPL", "Apple Inc.", 340.0)
    closing = Time.utc(2026, 12, 23, 21)
    travel_to(closing + 2.hours)
    publish(live_quote("AAPL", price: 343.5, at: closing, opens_at: closing - 6.5.hours, closes_at: closing,
                               extended: extended_hours(:after, price: 345.0, at: 1.minute.ago)))

    expect(ask("/live-snapshot?symbols=AAPL").values).to eq(["$343.50 Close Dec 23"])
  end
end
