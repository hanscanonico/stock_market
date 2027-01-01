# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The markets of the period under way at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:symbols) { %w[^SP500TR XLK XLE AGG GC=F BTC-USD ^TNX] }

  before do
    travel_to Time.utc(2026, 12, 23, 20, 15)
    create(:asset_sync_run, :completed, category: "stock", finished_at: Time.utc(2026, 12, 23, 4))
    create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2026, 12, 22))
    { "^SP500TR" => [:index, 100, 110], "XLK" => [:etf, 200, 240], "XLE" => [:etf, 50, 55], "AGG" => [:etf, 100, 106],
      "GC=F" => [:commodity, 3000, 3600], "BTC-USD" => [:crypto, 80_000, 48_000], "^TNX" => [:interest_rate, 4.16, 5.01] }
      .each { |symbol, (type, *closes)| seed(type, symbol, closes) }
  end

  def seed(type, symbol, closes)
    asset = create(type, symbol: symbol, currency: "USD")
    seed_asset_values(asset, [Date.new(2025, 12, 31), Date.new(2026, 12, 22)]) { |_date, i| { close: closes[i] } }
    asset.refresh_price_cache!
  end

  def html = response.parsed_body
  def cells(rows) = rows.map { |row| row.css("th, td").map { it.text.squish } }
  def rows(group) = cells(html.css("##{group} tbody tr"))
  def headers(group) = html.css("##{group} thead th").map { it.text.squish }

  def refresh(period = 2026)
    get "/live-markets/#{period}", headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  def refreshed = html.css("turbo-stream").to_h { |stream| [stream["target"], stream.at_css("template").inner_html] }
  def refreshed_state(group) = Nokogiri::HTML5.fragment(refreshed.fetch("#{group}_state")).text.squish
  def refreshed_rows(group) = cells(Nokogiri::HTML5.fragment("<table>#{refreshed.fetch("#{group}_rows")}</table>").css("tr"))

  it "carries each market's year on to its current price, best first", :aggregate_failures do
    publish(live_quote("XLK", price: 204.0, previous_close: 240.0), live_quote("XLE", price: 56.0, previous_close: 55.0),
            live_quote("^TNX", price: 4.96, previous_close: 5.01), live_quote("GC=F", price: 3630.0, previous_close: 3600.0, at: 10.minutes.ago))
    get "/markets/2026"

    expect(rows("sectors")).to eq([["Energy XLE", "$56.00", "▲ +12.0%"], ["Technology XLK", "$204.00", "▲ +2.0%"]])
    expect(rows("yields")).to eq([["10 years ^TNX", "4.96%", "▲ +0.80 pts"]])
    expect(rows("commodities")).to eq([["Gold GC=F", "$3,630.00", "▲ +21.0%"]])
    expect(rows("bonds")).to eq([["All investment-grade bonds AGG", "$106.00", "▲ +6.0%"]])
    expect(html.at_css("main").text.squish).to include(
      "From the close of Dec 31, 2025. Prices follow the markets while they are open.",
      "The S&P 500 returned +10.0% with dividends, US bonds +6.0%, gold +21.0% and bitcoin −40.0%."
    )
    expect(%w[sectors commodities bonds].map { |group| headers(group) })
      .to eq([["Name", "Price Live", "Change"], ["Name", "Price Delayed", "Change"], ["Name", "Price Close Dec 22", "Change"]])
  end

  context "with a current price newer than the last close" do
    def numbers(html) = html.css("#year_numbers li").to_h { |item| [item["id"], item.css(".year-number-figure").map { it.text.squish }] }

    before do
      publish(live_quote("^SP500TR", price: 121.0, previous_close: 110.0), live_quote("BTC-USD", price: 52_800.0, previous_close: 48_000.0),
              live_quote("XLK", price: 204.0, previous_close: 240.0), live_quote("XLE", price: 56.0, previous_close: 55.0),
              live_quote("AGG", price: 106.0, previous_close: 106.0), live_quote("GC=F", price: 3600.0, previous_close: 3600.0))
    end

    it "sets the year's numbers at the prices of the rows below, and says which figures count closes", :aggregate_failures do
      get "/markets/2026"

      expect(numbers(html)).to include("year_number_with_dividends" => ["+21.0%"],
                                       "year_number_markets" => ["US stocks +21.0%", "Bitcoin −34.0%"],
                                       "year_number_sectors" => ["Energy +12.0%", "Technology +2.0%"])
      expect(html.at_css("#market_headlines").text).to include("+21.0% with dividends", "bitcoin −34.0%")
      expect(html.at_css("#year_numbers").text.squish)
        .to include("follow the markets while they are open", "The other figures count the closes to that of New York on December 22, 2026.")
    end

    it "refreshes them with the rows" do
      refresh

      expect(numbers(Nokogiri::HTML5.fragment(refreshed.fetch("year_numbers"))))
        .to include("year_number_with_dividends" => ["+21.0%"], "year_number_markets" => ["US stocks +21.0%", "Bitcoin −34.0%"])
    end
  end

  context "with a sector price still on its way" do
    before do
      publish(live_quote("^SP500TR", price: 121.0, previous_close: 110.0), live_quote("BTC-USD", price: 52_800.0, previous_close: 48_000.0),
              live_quote("XLE", price: 56.0, previous_close: 55.0), live_quote("AGG", price: 106.0, previous_close: 106.0),
              live_quote("GC=F", price: 3600.0, previous_close: 3600.0))
    end

    it "refreshes the year's numbers with the headline and the ranking" do
      refresh

      expect(refreshed.keys).to include("market_headlines", "year_numbers", "ranked_markets")
      expect(refreshed["year_numbers"]).to include("+21.0%", "−34.0%")
    end
  end

  it "refreshes the figures and their summary", :aggregate_failures do
    publish(*symbols.map { |symbol| live_quote(symbol, price: Asset.find_by!(symbol: symbol).current_price * 1.1) })
    refresh

    expect(refreshed.keys).to eq(["market_headlines", "year_numbers", "ranked_markets", *%w[us_stocks sectors bonds commodities crypto yields].flat_map { ["#{it}_state", "#{it}_rows"] }])
    expect(refreshed["market_headlines"]).to include("+21.0% with dividends", "bitcoin −34.0%")
    expect(Nokogiri::HTML5.fragment(refreshed["ranked_markets"]).css("li").map { it.text.squish })
      .to eq(["Gold +32.0%", "US stocks +21.0%", "US bonds +16.6%", "Bitcoin −34.0%"])
    expect(refreshed_state("bonds")).to eq("Live")
    expect(refreshed_rows("bonds")).to eq([["All investment-grade bonds AGG", "$116.60", "▲ +16.6%"]])
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
    expect(RefreshLiveQuotesJob).not_to have_been_enqueued
  end

  it "asks for all the prices at once, and keeps the figures shown until they come", :aggregate_failures do
    publish(live_quote("XLK"), live_quote("XLE"))
    refresh

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(match_array(symbols - %w[XLK XLE]), day: false).once
    expect(refreshed.keys).to eq(%w[sectors_state sectors_rows])
  end

  it "waits for the closes to follow a split before it counts the day", :aggregate_failures do
    publish(live_quote("XLK", price: 122.0, previous_close: 120.0))
    get "/markets/2026"

    expect(rows("sectors").first).to eq(["Technology XLK", "$240.00", "▲ +20.0%"])
  end

  it "counts a currency from the close the year ends at, not from a lone weekend quote", :aggregate_failures do
    euro = create(:foreign_exchange, symbol: "EURUSD=X")
    closes = { Date.new(2025, 12, 31) => 1.0, Date.new(2026, 12, 18) => 1.1, Date.new(2026, 12, 19) => 1.12 }
    seed_asset_values(euro, closes.keys) { |date, _i| { close: closes[date] } }
    euro.refresh_price_cache!
    get "/markets/2026"
    expect(headers("currencies").second).to eq("Price Close Dec 18")
    expect(rows("currencies").sole.drop(1)).to eq(["1.1000", "▲ +10.0%"])

    publish(live_quote("EURUSD=X", price: 1.12, previous_close: 1.12))
    get "/markets/2026"
    expect(headers("currencies").second).to eq("Price Live")
    expect(rows("currencies").sole.drop(1)).to eq(["1.1200", "▲ +12.0%"])
  end

  it "asks for the prices as a browser opens the page, and seldom once the markets are closed", :aggregate_failures do
    get "/markets/2026", headers: { "Sec-Fetch-Dest" => "document" }
    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(match_array(symbols), day: false).once

    session = { at: Time.utc(2026, 12, 23, 21), opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 21) }
    evening = extended_hours(:after, price: 118.0, at: Time.utc(2026, 12, 23, 22, 59))
    travel_to Time.utc(2026, 12, 23, 23)
    publish(*symbols.map { |symbol| live_quote(symbol, price: 117.0, extended: evening, **session) })
    refresh
    expect(response.headers["X-Next-Update"]).to eq("300")
    expect(refreshed_state("bonds")).to eq("Close Dec 23")
    expect(refreshed_rows("bonds").sole[1]).to eq("$117.00")
  end

  it "gives each group the state of its own prices, on the page and at each update", :aggregate_failures do
    seed_asset_values(Asset.find_by!(symbol: "BTC-USD"), [Date.new(2026, 12, 23)]) { { close: 47_000 } }
    Asset.find_by!(symbol: "BTC-USD").refresh_price_cache!
    get "/markets/2026"
    expect(headers("sectors").second).to eq("Price Close Dec 22")
    expect(headers("crypto").second).to eq("Price Close Dec 23")

    publish(live_quote("XLK", price: 204.0, previous_close: 240.0), asked: symbols)
    get followed_address("live_period"), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    expect(refreshed_state("sectors")).to eq("")
    expect(refreshed_rows("sectors").map(&:second)).to eq(["$55.00 Close Dec 22", "$204.00 Live"])
    expect(refreshed_rows("crypto").map(&:second)).to eq(["$47,000.00"])
  end

  it "names the start of a group that began on another day" do
    Assets::Value.where(asset: Asset.find_by!(symbol: "BTC-USD"), date: Date.new(2025, 12, 31)).update_all(date: Date.new(2025, 12, 30))
    get "/markets/2026"

    expect(html.at_css("#crypto p").text.squish).to start_with("From the close of Dec 30, 2025.")
  end

  it "leaves out the price a coin has in the next year", :aggregate_failures do
    travel_to Time.utc(2027, 1, 1, 1)
    publish(live_quote("BTC-USD", price: 96_000.0, zone: "UTC", opens_at: Time.utc(2027), closes_at: Time.utc(2027, 1, 2)))
    get "/markets/2026"

    expect(headers("crypto").second).to eq("Price Close Dec 22")
    expect(rows("crypto")).to eq([["Bitcoin BTC-USD", "$48,000.00", "▼ −40.0%"]])
  end

  it "keeps a finished year on its closes, and stops an open page", :aggregate_failures do
    Asset.where(symbol: symbols).find_each { |asset| seed_asset_values(asset, [Date.new(2024, 12, 31)]) { { close: 90 } } }
    get "/markets/2025"
    expect(html.at_css("main").text).to include("to the close of Dec 31, 2025.")
    expect(html.at_css("#live_period")).to be_nil
    refresh(2025)
    expect(response).to have_http_status(:no_content)
  end

  it "carries the month and the quarter on from the closes they began at", :aggregate_failures do
    seed_asset_values(Asset.find_by!(symbol: "XLK"), [Date.new(2026, 9, 30), Date.new(2026, 11, 30)]) { |_date, i| { close: [160, 200][i] } }
    publish(live_quote("XLK", price: 220.0, previous_close: 240.0))

    { "12" => ["Nov 30, 2026", "▲ +10.0%"], "q4" => ["Sep 30, 2026", "▲ +37.5%"] }.each do |part, (first, change)|
      get "/markets/2026/#{part}"
      expect(html.at_css("main").text.squish).to include("From the close of #{first}. Prices follow the markets while they are open.")
      expect(html.at_css("#live_period")["data-live-quotes-url-value"]).to eq("/live-markets/2026/#{part}")
      expect(rows("sectors")).to eq([["Technology XLK", "$220.00", change]])

      refresh("2026/#{part}")
      expect(refreshed_rows("sectors")).to eq([["Technology XLK", "$220.00", change]])
    end
  end

  it "opens a month whole the night after its first session, before every market is imported", :aggregate_failures do
    travel_to Time.utc(2026, 12, 2, 4)
    Asset.find_by!(symbol: "KO").update!(current_price_date: Date.new(2026, 12, 1))
    Assets::Value.where(date: Date.new(2026, 12, 22)).update_all(date: Date.new(2026, 11, 30))
    Asset.where(symbol: symbols).find_each(&:refresh_price_cache!)
    seed_asset_values(Asset.find_by!(symbol: "^SP500TR"), [Date.new(2026, 12, 1)]) { { close: 111.1 } }
    publish(live_quote("XLK", price: 244.8, previous_close: 240.0, at: Time.utc(2026, 12, 1, 21), opens_at: Time.utc(2026, 12, 1, 14, 30), closes_at: Time.utc(2026, 12, 1, 21)))
    get "/markets/2026/12"

    expect(html.css("section table").size).to eq(6)
    expect(rows("us_stocks").sole.last).to eq("▲ +1.0%")
    expect(rows("sectors")).to eq([["Technology XLK", "$244.80 Close Dec 1", "▲ +2.0%"], ["Energy XLE", "$55.00 Close Nov 30", "0.0%"]])
    expect(html.at_css("#market_headlines").text).to include("gold 0.0%")
  end

  it "leaves out the price a market has in the next month", :aggregate_failures do
    seed_asset_values(Asset.find_by!(symbol: "BTC-USD"), [Date.new(2026, 10, 31), Date.new(2026, 11, 30)]) { |_date, i| { close: [50_000, 45_000][i] } }
    Asset.find_by!(symbol: "KO").update!(current_price_date: Date.new(2026, 11, 27))
    travel_to Time.utc(2026, 12, 1, 1)
    Assets::Value.where(date: Date.new(2026, 12, 1)..).delete_all
    Asset.where(symbol: symbols).find_each(&:refresh_price_cache!)
    publish(live_quote("BTC-USD", price: 60_000.0, previous_close: 45_000.0, zone: "UTC", opens_at: Time.utc(2026, 12, 1), closes_at: Time.utc(2026, 12, 2)))
    get "/markets/2026/11"

    expect(html.at_css("#live_period")).to be_present
    expect(headers("crypto").second).to eq("Price Close Nov 30")
    expect(rows("crypto")).to eq([["Bitcoin BTC-USD", "$45,000.00", "▼ −10.0%"]])
  end

  it "asks for the prices of a month and a quarter as a browser opens them", :aggregate_failures do
    seed_asset_values(Asset.find_by!(symbol: "XLK"), [Date.new(2026, 9, 30), Date.new(2026, 11, 30)]) { { close: 200 } }

    %w[12 q4].each do |part|
      clear_enqueued_jobs
      Rails.cache.clear
      get "/markets/2026/#{part}", headers: { "Sec-Fetch-Dest" => "document" }
      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["XLK"], day: false).once
    end
  end

  it "keeps a finished month and quarter on their closes", :aggregate_failures do
    Asset.where(symbol: symbols).find_each { |asset| seed_asset_values(asset, [Date.new(2026, 6, 30), Date.new(2026, 8, 31), Date.new(2026, 9, 30)]) { { close: 90 } } }

    %w[09 q3].each do |part|
      get "/markets/2026/#{part}"
      expect(html.at_css("main").text).to include("to the close of Sep 30, 2026.")
      expect(html.at_css("#live_period")).to be_nil
      refresh("2026/#{part}")
      expect(response).to have_http_status(:no_content)
    end
  end

  it "reads the month in French", :aggregate_failures do
    seed_asset_values(Asset.find_by!(symbol: "AGG"), [Date.new(2026, 11, 30)]) { { close: 100 } }
    publish(live_quote("AGG", price: 107.0))
    get "/fr/markets/2026/12"

    expect(html.at_css("h1").text).to eq("Les marchés en décembre 2026, à ce jour")
    expect(rows("bonds").sole.last).to match(/\A▲ \+7,0\s%\z/)
  end

  it "reads in French" do
    publish(live_quote("AGG", price: 107.0))
    get "/fr/markets/2026"

    expect(html.at_css("main").text.squish).to include("Depuis la clôture du 31 décembre 2025. Les prix suivent les marchés", "Obligations américaines : +7,0 %.")
  end
end
