# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The best and worst performing stocks at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:last_close) { Date.new(2026, 12, 22) }

  before do
    travel_to Time.utc(2026, 12, 23, 16)
    seed("NVDA", 150)
    seed("DELL", 130)
    seed("NKE", 60)
  end

  # Every period starts from a close of 100.
  def seed(symbol, close, on: last_close)
    stock = create(:stock, symbol: symbol, name: symbol, currency: "USD")
    seed_asset_values(stock, [Date.new(2025, 12, 23), Date.new(2025, 12, 31), Date.new(2026, 11, 23), last_close]) do |date, _i|
      { close: date == on ? close : 100 }
    end
    stock.refresh_price_cache!
  end

  def html = response.parsed_body
  def rows(scope) = scope.css("tbody tr").map { |row| row.css("td").map { it.text.squish } }
  def section(id) = rows(html.css("##{id}"))

  def refresh(path = "/live-markets/best-performing-stocks")
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  def refreshed
    stream = html.css("turbo-stream").sole
    expect(stream.to_h).to include("action" => "update", "method" => "morph", "target" => "live_performers")
    Nokogiri::HTML5.fragment(stream.at_css("template").inner_html)
  end

  it "carries each change on to the current price, in the order of the last close", :aggregate_failures do
    publish(live_quote("NVDA", price: 120.0, previous_close: 150.0), live_quote("DELL", price: 143.0, previous_close: 130.0),
            live_quote("NKE", price: 66.0, previous_close: 60.0))
    get "/best-performing-stocks"

    expect(price_headers("#year-to-date")).to eq(["Price Live"] * 2)
    expect(section("year-to-date")).to eq([["$120.00", "▲ +20.0%"], ["$143.00", "▲ +43.0%"], ["$66.00", "▼ -34.0%"]])
    expect(section("month")).to eq(section("year-to-date"))
    expect(html.at_css("main").text.squish).to include(
      "Prices follow the markets while they are open. The order is that of the close of Dec 22, 2026."
    ).and include("On the day a dividend comes off a price, the returns count it only once that day's close is in.")
  end

  it "gives the day of the session just over in the header of each list, before its closes are stored", :aggregate_failures do
    travel_to Time.utc(2026, 12, 23, 23)
    publish(closing_quote("NVDA", price: 120.0, previous_close: 150.0), closing_quote("DELL", price: 143.0, previous_close: 130.0),
            closing_quote("NKE", price: 66.0, previous_close: 60.0))
    get "/best-performing-stocks"

    expect(price_headers("#year-to-date")).to eq(["Price Close Dec 23"] * 2)
    expect(section("year-to-date").map(&:first)).to eq(%w[$120.00 $143.00 $66.00])
  end

  it "gives a stock without a current price its last close, with the date" do
    publish(live_quote("DELL", price: 143.0, previous_close: 130.0))
    get "/best-performing-stocks"

    expect(section("year").first).to eq(["$150.00 Close Dec 22", "▲ +50.0%"])
  end

  it "counts from the unrounded change of the last close" do
    Assets::Value.where(date: last_close).joins(:asset).where(assets: { symbol: "NVDA" }).update_all(close: 1050.04)
    Asset.find_by!(symbol: "NVDA").refresh_price_cache!
    publish(live_quote("NVDA", price: 1102.59, previous_close: 1050.04))
    get "/best-performing-stocks"

    expect(section("year").first.last).to eq("▲ +1,002.6%")
  end

  it "refreshes the lists, and asks for the prices that got old", :aggregate_failures do
    publish(live_quote("NVDA", price: 120.0, previous_close: 150.0), live_quote("DELL", price: 143.0, previous_close: 130.0),
            live_quote("NKE", price: 66.0, previous_close: 60.0))
    refresh("/fr/live-markets/best-performing-stocks")

    expect(refreshed.css("#year .asset-table-price-date").map { it.text.squish }).to eq(["En direct"] * 2)
    expect(rows(refreshed.at_css("#year")).first).to eq(["120,00 $", "▲ +20,0 %"])
    expect(refreshed.at_css(".list-notes").text).to include("L'ordre est celui de la clôture du 22 décembre 2026.")
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
    expect(RefreshLiveQuotesJob).not_to have_been_enqueued
  end

  it "keeps the lists shown until the prices that lack come", :aggregate_failures do
    publish(live_quote("NVDA", price: 120.0, previous_close: 150.0))
    refresh

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(%w[DELL NKE], day: false).once
    expect(html.css("turbo-stream")).to be_empty
  end

  it "asks as a browser opens the page, the stocks of the year so far first", :aggregate_failures do
    seed("AAA", 500)
    Assets::Value.where(date: Date.new(2025, 12, 31)).joins(:asset).where(assets: { symbol: "AAA" }).update_all(close: 500)
    stub_const("LiveQuotes::PriceList::MOST", 3)
    get "/fr/best-performing-stocks", headers: { "Sec-Fetch-Dest" => "document" }

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(%w[NVDA DELL NKE], day: false).once
    expect(html.at_css("#live_performers")["data-live-quotes-url-value"]).to eq("/fr/live-markets/best-performing-stocks")
  end

  it "keeps the ranking of a finished year through the first session of the next", :aggregate_failures do
    Assets::Value.where(date: last_close).update_all(date: Date.new(2026, 12, 31))
    Asset.find_each(&:refresh_price_cache!)
    travel_to Time.utc(2027, 1, 4, 16)
    publish(live_quote("NVDA", price: 120.0, previous_close: 150.0))
    get "/best-performing-stocks"

    expect(html.at_css("h1").text).to eq("Best and worst performing US stocks of 2026")
    expect(html.at_css("main").text.squish).to include("US stocks at the close of Dec 31, 2026.")
    expect(section("year-to-date").first).to eq(["$150.00", "▲ +50.0%"])
    refresh
    expect(response).to have_http_status(:no_content)
  end

  context "without live prices" do
    before { Flipper.disable(:live_quotes) }

    it "stays on the closes", :aggregate_failures do
      get "/best-performing-stocks"

      expect(section("year").first).to eq(["$150.00", "▲ +50.0%"])
      expect(html.at_css("#live_performers")).to be_nil
      refresh
      expect(response).to have_http_status(:not_found)
    end
  end
end
