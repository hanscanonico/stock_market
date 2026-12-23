# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Live quotes" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:evening) { Time.utc(2026, 12, 23, 20, 15) }
  let!(:apple) do
    create(:stock, symbol: "AAPL", name: "Apple", currency: "USD", current_price: 100, current_price_date: Date.new(2026, 12, 22))
  end

  before { travel_to(evening) }

  def ask(path = "/instruments/AAPL/live-quote")
    get path, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    response.parsed_body.text.squish
  end

  def next_update = response.headers["X-Next-Update"].to_i

  it "shows the live price beside the daily close", :aggregate_failures do
    publish(live_quote("AAPL", price: 102.5))

    expect(ask).to eq("$102.50 Live · Dec 23, 2026, 3:15 PM in New York ▲ +2.50% since the previous close " \
                      "The figures below use daily closes. The latest is $100.00, on Dec 22, 2026.")
    expect(next_update).to eq(15)
  end

  it "speaks French at the French address" do
    publish(live_quote("AAPL", price: 97.0))

    expect(ask("/fr/instruments/AAPL/live-quote"))
      .to include("En direct · 23 décembre 2026, 15:15 à New York ▼ -3.00% depuis la clôture précédente")
  end

  it "asks for a missing quote, shows the daily close meanwhile and comes back soon", :aggregate_failures do
    expect(ask).to include("$100.00 Daily close, Dec 22, 2026")
    expect(next_update).to eq(2)
    expect(RefreshLiveQuotesJob).to have_been_enqueued.with(["AAPL"]).once
  end

  it "asks for a newer quote and shows the last one meanwhile", :aggregate_failures do
    publish(live_quote("AAPL"))
    travel(11.seconds)

    expect(ask).to include("$110.00 Live")
    expect(next_update).to eq(2)
    expect(RefreshLiveQuotesJob).to have_been_enqueued.once
  end

  it "goes back to the daily close once it covers the session" do
    publish(live_quote("AAPL"))
    apple.update!(current_price: 111, current_price_date: Date.new(2026, 12, 23))

    expect(ask).to include("$111.00 Daily close, Dec 23, 2026")
  end

  it "shows the closing price until then, and waits longer", :aggregate_failures do
    publish(live_quote("AAPL", opens_at: 8.hours.ago, closes_at: 1.hour.ago, at: 1.hour.ago))

    expect(ask).to include("$110.00 Market closed · Dec 23, 2026, 2:15 PM in New York")
    expect(next_update).to eq(300)
  end

  it "comes back at the opening" do
    publish(live_quote("AAPL", opens_at: 40.seconds.from_now, closes_at: 7.hours.from_now, at: 17.hours.ago))
    ask

    expect(next_update).to eq(40)
  end

  it "gives a symbol the source doesn't know a minute" do
    publish(asked: ["AAPL"])
    ask

    expect(next_update).to eq(60)
  end

  it "shows the day's change of an asset without a price" do
    apple.update!(current_price: nil, current_price_date: nil, daily_change_percent: 1.25)

    expect(ask).to eq("▲ +1.25%")
  end

  it "moves a rate in points" do
    create(:interest_rate, symbol: "^TNX", current_price: 4.5, current_price_date: Date.new(2026, 12, 22))
    publish(live_quote("^TNX", price: 4.25, previous_close: 4.5))

    expect(ask("/instruments/%5ETNX/live-quote")).to include("4.25% Live", "▼ -0.25 pt since")
  end

  it "names a city without a translation, and UTC" do
    { "Europe/Paris" => "9:15 PM in Paris", "Asia/Hong_Kong" => "4:15 AM in Hong Kong", "UTC" => "8:15 PM UTC" }.each do |zone, text|
      publish(live_quote("AAPL", zone: zone))

      expect(ask).to include(text)
    end
  end

  it "stays out of search engines" do
    ask

    expect(response.headers["X-Robots-Tag"]).to eq("noindex")
  end

  it "doesn't know an unknown asset" do
    ask("/instruments/NOPE/live-quote")

    expect(response).to have_http_status(:not_found)
  end

  describe "the instrument page" do
    it "opens on a quote that is already there" do
      publish(live_quote("AAPL"))
      get "/instruments/AAPL"

      expect(response.parsed_body.at_css("#live_quote").text.squish).to start_with("$110.00 Live")
    end

    it "never asks for one itself" do
      get "/instruments/AAPL"

      expect(RefreshLiveQuotesJob).not_to have_been_enqueued
    end
  end

  context "with the feature switched off" do
    before { Flipper.disable(:live_quotes) }

    it "shows the daily close and asks for nothing", :aggregate_failures do
      publish(live_quote("AAPL"))
      get "/instruments/AAPL"

      expect(response.body).to include("Daily close, Dec 22, 2026")
      expect(response.body).not_to include("live-quote")
    end

    it "closes the address" do
      ask

      expect(response).to have_http_status(:not_found)
    end
  end
end
