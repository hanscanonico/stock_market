# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Live markets" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:symbols) { %w[^GSPC ^IXIC ^DJI BTC-USD GC=F EURUSD=X] }

  before do
    travel_to Time.utc(2026, 12, 23, 20, 15)
    { index: %w[^GSPC ^IXIC ^DJI ^FCHI], crypto: %w[BTC-USD], commodity: %w[GC=F], foreign_exchange: %w[EURUSD=X] }.each do |type, all|
      all.each { |symbol| create(type, symbol: symbol, currency: "USD", current_price: 100, daily_change_percent: 1.5, current_price_date: Date.new(2026, 12, 22)) }
    end
  end

  def strip(path = "/live-markets")
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.css(".market-strip-item").map { |item| item.text.squish }
  end

  it "shows each live price, or the daily close of a market without one", :aggregate_failures do
    publish(live_quote("^GSPC", price: 102.5), live_quote("GC=F", price: 97.0, at: 10.minutes.ago),
            live_quote("^DJI", price: 100.0, at: 2.hours.ago, opens_at: 8.hours.ago, closes_at: 2.hours.ago))

    expect(strip).to eq(["S&P 500 102.50 +2.50% Live", "Nasdaq 100.00 +1.50% Close Dec 22", "Dow Jones 100.00 0.00% Close Dec 23",
                         "Bitcoin $100.00 +1.50% Close Dec 22", "Gold $97.00 -3.00% Delayed", "EUR/USD $100.0000 +1.50% Close Dec 22"])
    expect(response.parsed_body.css(".market-strip-change").map { it["class"].split.last })
      .to eq(%w[positive positive unchanged positive negative positive])
  end

  it "offers to keep the screen on where prices are watched, not on the home page", :aggregate_failures do
    publish(live_quote("^GSPC", price: 102.5))

    { "/" => ["Pause updates"], "/markets-today" => ["Pause updates", "Keep screen on"] }.each do |path, buttons|
      get path
      expect(response.parsed_body.css("main .live-pause, main .screen-on").map(&:text)).to eq(buttons)
    end
  end

  it "dates a price that moves, for a copy of the page read later", :aggregate_failures do
    publish(live_quote("^GSPC", price: 102.5))

    { "/" => ".market-strip-item", "/markets-today" => ".asset-table-price" }.each do |path, place|
      get path
      moment = response.parsed_body.at_css("#{place} .live-quote-status time")
      expect(moment.text).to eq("Live")
      expect(moment["datetime"]).to eq("2026-12-23T15:15:00-05:00")
      expect(moment["title"].squish).to eq("Dec 23, 2026, 3:15 PM in New York")
    end

    get "/instruments?search=GSPC"
    expect(response.parsed_body.at_css("td.asset-table-price [data-price]")["title"].squish).to eq("Dec 23, 2026, 3:15 PM in New York")
  end

  it "puts Paris first in French" do
    publish(live_quote("^FCHI", price: 101.0))

    expect(strip("/fr/live-markets").first(2)).to eq(["CAC 40 101,00 +1,00 % En direct", "S&P 500 100,00 +1,50 % Clôture 22 déc."])
  end

  describe "the state of the prices" do
    def states = response.parsed_body.css(".market-strip-item .live-quote-status:not(.visually-hidden)").map { it.text.squish }
    def shared = response.parsed_body.at_css(".market-strip-line").text.squish

    it "is given once for those that share it, and beside each of the others", :aggregate_failures do
      publish(live_quote("BTC-USD"))
      strip

      expect(shared).to eq("Close Dec 22 All markets Pause updates")
      expect(states).to eq(["Live"])
    end

    it "is given once during the session too", :aggregate_failures do
      publish(*(symbols - ["GC=F"]).map { |symbol| live_quote(symbol) }, live_quote("GC=F", at: 10.minutes.ago))
      strip

      expect(shared).to start_with("Live All markets")
      expect(states).to eq(["Delayed"])
    end

    it "is given once to a reader who paused the updates, for live and delayed prices alike", :aggregate_failures do
      publish(*symbols.first(3).map { |symbol| live_quote(symbol) }, live_quote("BTC-USD", at: 10.minutes.ago), closing_quote("GC=F"), closing_quote("EURUSD=X"))
      get "/live-markets", headers: { "Accept" => "text/vnd.turbo-stream.html", "X-Prices-Paused" => "1" }

      expect(shared).to eq("Paused All markets Resume updates")
      expect(states).to eq(["Close Dec 23", "Close Dec 23"])
    end

    it "stays with each price for screen readers, which skip the shared one", :aggregate_failures do
      expect(strip.first).to eq("S&P 500 100.00 +1.50% Close Dec 22")
      expect(response.parsed_body.at_css(".market-strip-line [aria-hidden=true]").text.squish).to eq("Close Dec 22")
    end

    it "is beside each price in the evening, as the futures of the indexes have their own", :aggregate_failures do
      travel_to Time.utc(2026, 12, 23, 22, 30)
      futures = extended_hours(:futures, price: 100.3, base: 100.0, at: 1.minute.ago, closes_at: 1.day.from_now)
      publish(closing_quote("^GSPC", extended: futures), closing_quote("^IXIC", extended: futures), closing_quote("^DJI"),
              live_quote("BTC-USD"), closing_quote("GC=F"), live_quote("EURUSD=X"))
      strip

      expect(shared).to eq("All markets Pause updates")
      expect(states).to eq(["Futures +0.30%", "Futures +0.30%", "Close Dec 23", "Live", "Close Dec 23", "Live"])
    end
  end

  it "leaves the year out of the last closes of December, like the list below it", :aggregate_failures do
    travel_to Time.utc(2027, 1, 2, 12)
    get "/"

    expect(response.parsed_body.at_css(".market-strip-line").text.squish).to start_with("Close Dec 22 All markets")
    expect(response.parsed_body.at_css(".asset-table-price-date").text.squish).to eq("Close Dec 22")
  end

  it "asks for all the prices it lacks at once, and comes back soon", :aggregate_failures do
    publish(live_quote("^GSPC"))
    strip

    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(symbols - ["^GSPC"], day: true).once
    expect(response.headers).to include("X-Next-Update" => "1", "X-Robots-Tag" => "noindex")
  end

  it "asks for nothing while its prices are fresh", :aggregate_failures do
    publish(*symbols.map { |symbol| live_quote(symbol) })
    strip

    expect(RefreshLiveQuotesJob).not_to have_been_enqueued
    expect(response.headers["X-Next-Update"]).to eq("15")
  end

  describe "the line of the day" do
    def lines = response.parsed_body.css(".market-strip-item").map { |item| item.at_css(".day-line polyline") }
    def day(*prices) = prices.each_with_index.map { |price, i| [(55 - (i * 5)).minutes.ago.to_i, price] }

    it "is beside each market whose prices are known, with the low and the high of every half-hour", :aggregate_failures do
      publish(live_quote("^GSPC", price: 102.0, points: day(100.5, 101, 101.2, 99.0, 101, 101, 101, 103.0, 101)), live_quote("^IXIC", price: 98.0, points: day(*[99.0] * 9)))
      strip

      expect(lines.map { |line| line && line["class"].split.last }).to eq(["is-positive", "is-negative", nil, nil, nil, nil])
      expect(lines.first["points"].split.map { it.split(",").last }).to eq(%w[62.5 45.0 100.0 50.0 0.0 25.0])
    end

    it "is asked for again after five minutes, with the prices", :aggregate_failures do
      publish(*symbols.map { |symbol| live_quote(symbol, drawn_at: 6.minutes.ago) })
      strip
      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(symbols, day: true).once
    end

    it "isn't asked for with prices that are the only ones to have aged" do
      publish(*symbols.map { |symbol| live_quote(symbol).with(fetched_at: 20.seconds.ago) })
      strip

      expect(RefreshLiveQuotesJob).to have_been_enqueued.with(symbols, day: false).once
    end
  end

  describe "on the home page" do
    def shown_at(path)
      get path
      response.parsed_body.css(".market-strip-item").size
    end

    it "is above the list for guests and members, in both languages", :aggregate_failures do
      expect(shown_at("/")).to eq(6)
      expect(shown_at("/fr")).to eq(6)

      sign_in create(:user)
      expect(shown_at("/")).to eq(6)
    end

    it "is left out of the lists", :aggregate_failures do
      ["/?category=stock", "/?search=apple", "/instruments"].each { |path| expect(shown_at(path)).to eq(0) }
    end

    it "leaves out a market without a price" do
      Asset.find_by!(symbol: "GC=F").update!(current_price: nil, current_price_date: nil)

      expect(shown_at("/")).to eq(5)
    end
  end

  context "with the feature switched off" do
    before { Flipper.disable(:live_quotes) }

    it "shows the daily closes and never updates them", :aggregate_failures do
      publish(live_quote("^GSPC", price: 102.5))
      get "/"

      expect(response.parsed_body.at_css(".market-strip-item").text.squish).to eq("S&P 500 100.00 +1.50% Close Dec 22")
      expect(response.parsed_body.at_css(".market-strip-line").text.squish).to eq("Close Dec 22 All markets")
      expect(response.body).not_to include("live-markets")

      strip
      expect(response).to have_http_status(:not_found)
    end
  end
end
