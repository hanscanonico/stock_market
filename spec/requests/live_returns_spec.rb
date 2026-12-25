# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Returns and yearly range beside a live price" do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let!(:apple) { create(:stock, symbol: "AAPL", name: "Apple", currency: "USD") }

  # 100 on December 22, after 80 a week before and between 60 and 120 over the year.
  before do
    travel_to(Time.utc(2026, 12, 23, 20, 15))
    closes = { "2025-12-20" => 60.0, "2025-12-31" => 120.0, "2026-11-20" => 100.0, "2026-12-16" => 80.0, "2026-12-22" => 100.0 }
    seed_asset_values(apple, closes.keys.map(&:to_date)) { |_date, i| { close: closes.values[i] } }
    apple.refresh_price_cache!
  end

  # The content of a stream's template is out of reach of a plain search.
  def returns = page.css(".returns-label").to_h { |label| [label.text, label.next_element.text] }

  def page = Nokogiri::HTML5.fragment(response.body.gsub(%r{</?template>}, ""))
  def range = page.css(".key-figure.is-wide").last.at_css(".key-figure-note").text

  def chart_point = page.at_css("#live_chart_point").attributes.transform_values(&:value).except("id", "hidden")

  def open_page(path = "/instruments/AAPL") = get(path)

  def refresh(symbol = "AAPL")
    get("/instruments/#{symbol}/live-quote", headers: { "Accept" => "text/vnd.turbo-stream.html" })
  end

  it "follow it on the page and in its refreshes", :aggregate_failures do
    publish(live_quote("AAPL", price: 90.0, previous_close: 100.0))

    %i[open_page refresh].each do |ask|
      send(ask)
      expect(returns).to include("1W" => "+12.50%", "1M" => "-10.00%", "YTD" => "-25.00%", "3Y" => "—")
      expect(range).to eq("25.00% below the high")
    end
    expect(response.body).to include('action="update" target="live_return_1w"')
  end

  it "come with the last point of the chart, on the page and in its refreshes", :aggregate_failures do
    %w[/instruments/AAPL /instruments/AAPL?start_date=2026-12-01&end_date=2026-12-23].each do |path|
      open_page(path)
      expect(chart_point).to eq("data-stock-chart-target" => "livePoint")
      expect(page.at_css("#chart_caption [hidden]").text).to start_with("The last point is the current price")
    end

    publish(live_quote("AAPL", price: 90.5, previous_close: 100.0, low: 89.5, high: 91.0))
    %i[open_page refresh].each do |ask|
      send(ask)
      expect(chart_point).to include("data-date" => "2026-12-23", "data-price" => "90.5", "data-low" => "89.5", "data-high" => "91.0",
                                     "data-note" => "day in progress")
      expect(page.at_css("#live_chart_point")["hidden"]).to be_nil
    end
    expect(response.body).to include('action="replace" target="live_chart_point"')

    publish(live_quote("AAPL", price: 90.5, opens_at: 5.hours.ago, closes_at: 1.hour.ago))
    refresh
    expect(chart_point).to eq("data-stock-chart-target" => "livePoint", "data-date" => "2026-12-23", "data-price" => "90.5")

    publish(live_quote("AAPL", price: 51.0, previous_close: 50.0, at: 1.second.from_now))
    refresh
    expect(chart_point).to eq("data-stock-chart-target" => "livePoint")
  end

  it "leave the chart alone in a comparison, another currency or a period already over", :aggregate_failures do
    [create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD"), create(:stock, symbol: "MSFT", currency: "USD")].each do |asset|
      seed_asset_values(asset, (Date.new(2025, 12, 15)..Date.new(2026, 12, 22)).to_a) { { close: 1.25 } }
    end
    publish(live_quote("AAPL", price: 90.5))

    %w[compare_with=MSFT display_currency=EUR end_date=2026-12-22].each do |choice|
      open_page("/instruments/AAPL?#{choice}")
      expect(page.at_css("#asset_content, .chart-body")).to be_present
      expect(page.at_css("#live_chart_point")).to be_nil
    end
  end

  it "stay on the last close without a price, or once that session is stored", :aggregate_failures do
    open_page
    expect(returns).to include("1W" => "+25.00%", "YTD" => "-16.67%")
    expect(range).to eq("16.67% below the high")

    publish(live_quote("AAPL", price: 90.0, at: 1.day.ago))
    open_page
    expect(returns).to include("1W" => "+25.00%")
    expect(range).to eq("16.67% below the high")
  end

  it "stay on the last close on the day of a split, which our closes don't know yet, without a range", :aggregate_failures do
    publish(live_quote("AAPL", price: 51.0, previous_close: 50.0))
    open_page

    expect(returns).to include("1W" => "+25.00%")
    expect(page.at_css(".key-figures").text).not_to include("52-week range")
  end

  it "count a rate in points", :aggregate_failures do
    rate = create(:interest_rate, symbol: "^IRX", name: "13-week bill", currency: "USD")
    seed_asset_values(rate, [Date.new(2026, 12, 15), Date.new(2026, 12, 21)]) { |_date, i| { close: [0.05, 0.02][i] } }
    rate.refresh_price_cache!
    publish(live_quote("^IRX", price: 0.03, previous_close: 0.02))
    open_page("/instruments/%5EIRX")
    expect(returns).to include("1W" => "-0.02 pt")
    refresh("%5EIRX")
    expect(returns).to include("1W" => "-0.02 pt")
  end

  it "are left out for a newcomer without any close", :aggregate_failures do
    create(:stock, symbol: "NEWCO", current_price: nil, current_price_date: nil)
    publish(live_quote("NEWCO"))
    open_page("/instruments/NEWCO")

    expect(response).to have_http_status(:ok)
    expect(returns).to be_empty
  end

  it "follow a coin that moved a lot since the last close we have", :aggregate_failures do
    coin = create(:crypto, symbol: "SOL-USD", name: "Solana", currency: "USD")
    seed_asset_values(coin, [Date.new(2026, 12, 14), Date.new(2026, 12, 21)]) { |_date, i| { close: [80.0, 100.0][i] } }
    coin.refresh_price_cache!
    publish(live_quote("SOL-USD", price: 60.0, previous_close: 70.0))
    open_page("/instruments/SOL-USD")

    expect(returns).to include("1W" => "-25.00%")
  end

  context "with a coin on January 1, before its close of the day before is stored" do
    before do
      travel_to(Time.utc(2027, 1, 1, 1))
      coin = create(:crypto, symbol: "SOL-USD", name: "Solana", currency: "USD")
      closes = { "2025-12-31" => 50.0, "2026-12-25" => 80.0, "2026-12-29" => 90.0, "2026-12-30" => 100.0 }
      seed_asset_values(coin, closes.keys.map(&:to_date)) { |_date, i| { close: closes.values[i] } }
      coin.refresh_price_cache!
    end

    def publish_coin(at: Time.utc(2027, 1, 1, 0, 59))
      publish(live_quote("SOL-USD", price: 126.0, previous_close: 120.0, at: at, zone: "UTC",
                                    opens_at: Time.utc(2027, 1, 1), closes_at: Time.utc(2027, 1, 1, 23, 59)))
    end

    it "count the year from that close, and the week from its own", :aggregate_failures do
      publish_coin

      [-> { open_page("/instruments/SOL-USD") }, -> { refresh("SOL-USD") }].each do |ask|
        ask.call
        expect(returns).to include("1W" => "+57.50%", "YTD" => "+5.00%")
      end
    end

    it "open the chart of the year on the last stored close", :aggregate_failures do
      publish_coin
      open_page("/instruments/SOL-USD?range=ytd")

      expect(page.at_css("[aria-current] .returns-label").text).to eq("YTD")
      expect(page.at_css("#chart_caption").text.squish).to start_with("$100.00 on Dec 30, 2026")
    end
  end

  it "say so once the price leaves the range", :aggregate_failures do
    { 121.0 => "Above the high", 120.0 => "At the high", 55.0 => "Under the low, 54.17% below the high" }.each do |price, words|
      publish(live_quote("AAPL", price: price))
      open_page
      expect(range).to eq(words)
    end
  end

  it "keep the last close in another currency, for want of a current rate", :aggregate_failures do
    euro = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    seed_asset_values(euro, (Date.new(2025, 12, 15)..Date.new(2026, 12, 22)).to_a) { { close: 1.25 } }
    publish(live_quote("AAPL", price: 90.0))
    open_page("/instruments/AAPL?display_currency=EUR")

    expect(returns).to include("1W" => "+25.00%")
    expect(page.at_css("[id^=live_return]")).to be_nil
    expect(page.text).to include("Returns in EUR, up to the close of Dec 22, 2026.")
  end

  it "date the converted ones from their own last close", :aggregate_failures do
    euro = create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    seed_asset_values(euro, (Date.new(2025, 12, 15)..Date.new(2026, 12, 22)).to_a) { { close: 1.25 } }

    [nil, Date.new(2026, 12, 23)].each do |cached|
      apple.update!(current_price_date: cached)
      open_page("/instruments/AAPL?display_currency=EUR")
      expect(page.text).to include("Returns in EUR, up to the close of Dec 22, 2026.")
    end
  end

  it "speak French" do
    publish(live_quote("AAPL", price: 90.0))
    open_page("/fr/instruments/AAPL")

    expect(range).to eq("25,00\u00a0% sous le plus haut")
  end
end
