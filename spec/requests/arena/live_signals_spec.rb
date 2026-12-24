# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena signals at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"
  include_context "with signals of the day"

  def ask(path) = get(path, headers: { "Accept" => "text/vnd.turbo-stream.html" })

  def traded
    response.parsed_body.css(".arena-traded").first.css("dt, dd").map { |node| node.text.squish }
  end

  it "says which tests would trade at the current price", :aggregate_failures do
    price_of("SPY", 120.0)
    get "/alpha-arena/signals"

    expect(traded).to eq(["Would buy", "S&P 500 (SPY): Breakout", "Would sell", "S&P 500 (SPY): RSI 30 to 70"])
    expect(response.body).to include("2 tests have a new price. At that price, 2 would buy or sell.",
                                     "Some prices come 15 minutes late.")
    expect(response.body).not_to include("Checked once a day only")
    expect(response.parsed_body.at_css("#live_signals")["data-live-quotes-url-value"]).to eq("/live-signals")
  end

  it "follows the prices of an open page, in French too", :aggregate_failures do
    store("supertrend", "SPY")
    price_of("SPY", 101.0)
    ask "/fr/live-signals"

    expect(traded).to eq(["Achats", "Aucun test", "Ventes", "Aucun test"])
    expect(response.body).to include("2 tests ont un nouveau prix. À ce prix, aucun n&#39;achèterait", "Vérifiées une fois par jour seulement", "Supertrend")
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
  end

  it "asks for the prices as the page opens, and waits for them", :aggregate_failures do
    get "/alpha-arena/signals", headers: { "Sec-Fetch-Dest" => "document" }
    expect(response.body).to include("There is no new price to check yet.")
    expect(enqueued_jobs.map { |job| job["arguments"].first }).to eq([%w[SPY]])

    ask "/live-signals"
    expect(response.body).to be_empty
    expect(response.headers["X-Next-Update"]).to eq("1")
  end

  it "keeps to the closes with current prices switched off", :aggregate_failures do
    Flipper.disable(:live_quotes)
    get "/alpha-arena/signals"
    expect(response.body).not_to include("At the newest prices")

    ask "/live-signals"
    expect(response).to have_http_status(:not_found)
  end

  it "has nothing to follow without several tests" do
    Arena::Backtest.last.destroy!
    ask "/live-signals"

    expect(response).to have_http_status(:not_found)
  end
end
