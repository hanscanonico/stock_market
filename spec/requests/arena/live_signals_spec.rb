# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena signals at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"
  include_context "with signals of the day"

  def ask(path) = get(path, headers: { "Accept" => "text/vnd.turbo-stream.html" })

  def traded
    response.parsed_body.css(".arena-traded").first.css("dt, dd").map do |node|
      (node.css("div").presence || [node]).map { |line| line.text.squish }.join(" / ")
    end
  end

  it "says which tests would trade at the current price", :aggregate_failures do
    steady_stock("QQQ")
    store("breakout", "QQQ")
    price_of("SPY", 120.0)
    price_of("QQQ", 120.0)
    get "/alpha-arena/signals"

    expect(traded).to eq(["Would buy", "S&P 500 (SPY): Breakout / Nasdaq-100 (QQQ): Breakout",
                          "Would sell", "S&P 500 (SPY): RSI 30 to 70"])
    expect(response.body).to include("3 tests have a new price. At that price, 3 would buy or sell.",
                                     "Some prices come 15 minutes late.")
    expect(response.body).not_to include("Not checked yet")
    expect(response.parsed_body.at_css("#live_signals")["data-live-quotes-url-value"]).to eq("/live-signals")
  end

  it "follows the prices of an open page, in French too", :aggregate_failures do
    store("supertrend", "SPY")
    price_of("SPY", 101.0)
    ask "/fr/live-signals"

    expect(traded).to eq(["Achats", "Aucun test", "Ventes", "Aucun test"])
    expect(response.body).to include("2 tests ont un nouveau prix. À ce prix, aucun n&#39;achèterait", "Pas encore vérifiées, faute du plus haut et du plus bas du jour\u00a0: Supertrend.")
    expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
  end

  it "asks for the prices as the page opens, and waits for them", :aggregate_failures do
    get "/alpha-arena/signals", headers: { "Sec-Fetch-Dest" => "document" }
    expect(response.body).to include("There is nothing new to check yet.")
    expect(enqueued_jobs.map { |job| job["arguments"].first }).to eq([%w[SPY]])

    ask "/live-signals"
    expect(response.body).to be_empty
    expect(response.headers["X-Next-Update"]).to eq("1")
  end

  it "keeps to the closes with current prices switched off", :aggregate_failures do
    Flipper.disable(:live_quotes)
    %w[signals examples/breakout/spy strategies/spy].each do |page|
      get "/alpha-arena/#{page}"
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to match(/At the newest prices|live_signal/)
    end

    %w[/live-signals /live-signals/spy /live-signals/spy/breakout].each do |address|
      ask address
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the page of one test" do
    def followed = response.parsed_body.at_css("#live_signal")

    it "says what a test that holds would do, then follows the price", :aggregate_failures do
      price_of("SPY", 101.0)
      get "/alpha-arena/examples/rsi-30-70/spy"
      expect(followed.text.squish).to eq("At the newer price of $101.00, it would stay invested.")
      expect(followed["data-live-quotes-url-value"]).to eq("/live-signals/spy/rsi-30-70")

      price_of("SPY", 120.0)
      ask "/live-signals/spy/rsi-30-70"
      expect(response.body).to include("At the newer price of $120.00, it would sell.")
    end

    it "says what a test in cash would do, in French too", :aggregate_failures do
      price_of("SPY", 101.0)
      get "/fr/alpha-arena/examples/breakout/spy"
      expect(followed.text.squish).to eq("Au prix plus récent de 101,00 $, elle resterait en liquidités.")

      price_of("SPY", 120.0)
      ask "/live-signals/spy/breakout"
      expect(response.body).to include("At the newer price of $120.00, it would buy.")
    end

    it "stays silent until the day has a price", :aggregate_failures do
      get "/alpha-arena/examples/breakout/spy", headers: { "Sec-Fetch-Dest" => "document" }

      expect(followed.text).to be_blank
      expect(enqueued_jobs.map { |job| job["arguments"].first }).to eq([%w[SPY]])
    end

    it "answers with the stored close until the test runs on it", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 24, 6))
      spy = Asset.find_by_symbol("SPY")
      create(:stock_value, asset: spy, date: Date.new(2026, 12, 23), open: 100.0, high: 120.0, low: 99.0, close: 120.0)
      spy.refresh_price_cache!
      get "/alpha-arena/examples/breakout/spy"

      expect(followed.text.squish).to eq("At the close of Dec 23, 2026, $120.00, it would buy.")
    end

    it "answers for Supertrend too, once the day's high and low are there", :aggregate_failures do
      store("supertrend", "SPY", { "2026-12-01" => "buy" })
      price_of("SPY", 50.0)
      ask "/live-signals/spy/supertrend"
      expect(response.body).not_to include("it would")

      price_of("SPY", 50.0, low: 49.0, high: 101.0)
      ask "/live-signals/spy/supertrend"
      expect(response.body).to include("At the newer price of $50.00, it would sell.")
    end

    it "follows nothing for a list, nor for an unknown test", :aggregate_failures do
      create(:arena_backtest, :example, example_key: "breakout")
      get "/alpha-arena/examples/breakout"
      expect(response).to have_http_status(:ok)
      expect(followed).to be_nil

      %w[spy/supertrend spy/unknown unknown/breakout].each do |test|
        ask "/live-signals/#{test}"
        expect(response).to have_http_status(:not_found)
      end
    end

    it "keeps what it shows until the price comes, and never reads the test's history", :aggregate_failures do
      queries = []
      ActiveSupport::Notifications.subscribed(->(*, event) { queries << event[:sql] }, "sql.active_record") do
        ask "/live-signals/spy/breakout"
      end

      expect(response).to have_http_status(:ok)
      expect(response.body).to be_empty
      expect(queries.grep(/FROM "arena_backtests"/)).to be_one
      expect(queries.join).not_to match(/arena_backtests\.\*|"equity"/)
    end
  end

  describe "the page of one asset" do
    it "lists its tests that would trade, without naming the asset again", :aggregate_failures do
      steady_stock("QQQ")
      store("breakout", "QQQ")
      price_of("SPY", 120.0)
      get "/alpha-arena/strategies/spy"

      expect(traded).to eq(["Would buy", "Breakout", "Would sell", "RSI 30 to 70"])
      expect(response.body).to include("2 tests have a new price. At that price, 2 would buy or sell.")
      expect(response.parsed_body.at_css("#live_signals")["data-live-quotes-url-value"]).to eq("/live-signals/spy")
    end

    it "asks for its price as it opens, and counts a single test", :aggregate_failures do
      get "/alpha-arena/strategies/spy", headers: { "Sec-Fetch-Dest" => "document" }
      expect(enqueued_jobs.map { |job| job["arguments"].first }).to eq([%w[SPY]])

      Arena::Backtest.find_by(example_key: "rsi_30_70").update!(example_key: "supertrend")
      price_of("SPY", 101.0)
      ask "/live-signals/spy"
      expect(response.body).to include("1 test has a new price. None would buy or sell at that price.")
    end

    it "follows its price", :aggregate_failures do
      price_of("SPY", 101.0)
      ask "/live-signals/spy"
      expect(traded).to eq(["Would buy", "None", "Would sell", "None"])

      ask "/live-signals/unknown"
      expect(response).to have_http_status(:not_found)
    end
  end

  it "has nothing to follow without several tests" do
    Arena::Backtest.last.destroy!
    ask "/live-signals"

    expect(response).to have_http_status(:not_found)
  end
end
