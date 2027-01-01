# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Screens at current prices" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:session_date) { Date.new(2026, 12, 22) }
  let(:oversold) { { indicator_kind: "rsi", period: 14, output: "value", comparator: "is_below", threshold: 30 } }

  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    { "DOWN" => -1.0, "UP" => 1.0 }.each { |symbol, step| drifting_stock(symbol, step) }
  end

  # An RSI near 45: from 169, a fall of 15 brings it below 30.
  def undecided_stock(symbol)
    stock = create(:stock, symbol: symbol, name: "#{symbol} Inc.", currency: "USD")
    close = 175.0
    seed_asset_values(stock, Array.new(40) { |i| session_date - (39 - i) }) { |_date, i| { close: close += (i % 4).zero? ? 2.5 : -1.0 } }
    stock.refresh_price_cache!
    stock
  end

  # From 100, by +step+ a day: a year's low at 61 or high at 139.
  def drifting_stock(symbol, step)
    stock = create(:stock, symbol: symbol, name: "#{symbol} Inc.", currency: "USD")
    dates = Array.new(40) { |i| session_date - (39 - i) }
    seed_asset_values(stock, dates) { |_date, i| { close: 100.0 + (step * i) } }
    stock.refresh_price_cache!
  end

  def rows
    response.parsed_body.css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  def new_matches
    (response.parsed_body.at_css("#new_matches") || response.parsed_body.at_css("[target=new_matches] template")).text.squish
  end

  def update(url)
    get url, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    return {} if response.body.empty?

    response.parsed_body.css("turbo-stream").to_h do |stream|
      [(stream["target"] || stream["targets"])[/(live|value|listed)_[a-z]+/], stream.at_css("template").text.squish]
    end
  end

  describe "a ready-made screen" do
    it "shows the price of the moment beside the RSI of the last close", :aggregate_failures do
      publish(live_quote("DOWN", price: 63.05, previous_close: 61.0))
      get "/screeners/oversold-stocks"

      expect(price_headers).to eq(["Price Live"])
      expect(rows).to eq([["DOWN DOWN Inc.", "0.00 Now 13.62", "$63.05", "▲ +3.36%"]])
      expect(followed_address).to start_with("/live-screen/oversold-stocks")
      expect(response.body).to include("US stocks at the close of Dec 22, 2026. Prices follow the markets while they are open.",
                                       "During the session, the line under each RSI gives it at the current price.")
    end

    it "says of a match that it no longer is one, as the price moves", :aggregate_failures do
      get "/fr/screeners/oversold-stocks"
      expect(rows.sole.second).to eq("0,00")
      expect(price_headers).to eq(["Prix Clôture 22 déc."])

      publish(live_quote("DOWN", price: 67.0, previous_close: 61.0), live_quote("UP", price: 139.0, previous_close: 139.0))
      expect(update(followed_address)).to include("listed_state" => "En direct", "live_price" => "67,00 $", "value_now" => "Actuel 31,58, hors critère")
      expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
    end

    it "adds the stocks that come to match during the session", :aggregate_failures do
      last_close = undecided_stock("LATE").current_price
      get "/screeners/oversold-stocks"
      address = followed_address
      expect(new_matches).to eq("While New York is open, the new stocks that meet this condition appear here.")
      expect(response.body).not_to include("new ones since then", "new one since then")

      publish(live_quote("LATE", price: last_close, previous_close: last_close))
      get address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(new_matches).to include("New since the last close", "among the 2 stocks that were closest", "None at the moment.")

      publish(live_quote("LATE", price: last_close - 15, previous_close: last_close))
      get address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(new_matches).to match(/Price Live 1 day LATE LATE Inc\. 2\d\.\d\d \$#{last_close - 15}0 ▼/)
      expect(response.parsed_body.at_css("[target=new_matches_link] template").text.squish).to eq("See the new one since then")
    end

    it "keeps the day of the matches that it doesn't follow above them", :aggregate_failures do
      drifting_stock("FALL", -1.0)
      stub_const("LiveQuotes::PriceList::MOST", 1)
      get "/screeners/oversold-stocks"
      expect(price_headers).to eq(["Price Close Dec 22"])

      publish(live_quote("DOWN", price: 60.0, previous_close: 61.0))
      expect(update(followed_address)).to include("live_price" => "$60.00 Live").and(satisfy { |answer| answer.exclude?("listed_state") })
    end

    it "gives the day of the closes above the new ones too, once the session is over", :aggregate_failures do
      last_close = undecided_stock("LATE").current_price
      travel_to Time.utc(2026, 12, 23, 23)
      publish(closing_quote("LATE", price: last_close - 15, previous_close: last_close))
      get "/screeners/oversold-stocks"

      expect(price_headers("#new_matches")).to eq(["Price Close Dec 23"])
      expect(new_matches).to match(/LATE Inc\. 2\d\.\d\d \$#{last_close - 15}0 ▼/)
    end

    it "follows the stocks near the threshold without any match", :aggregate_failures do
      Asset.find_by_symbol("DOWN").destroy!
      get "/fr/screeners/oversold-stocks", headers: { "Sec-Fetch-Dest" => "document" }

      expect(response.body).to include("les nouvelles actions qui remplissent cette condition", "Les prix suivent les marchés pendant leur ouverture.")
      expect(followed_address).to eq("/fr/live-screen/oversold-stocks")
      expect(enqueued_jobs.sole["arguments"].first).to eq(%w[UP])
    end

    it "has no address for another screen" do
      get "/live-screen/nothing"

      expect(response).to have_http_status(:not_found)
    end

    it "counts only the matches it can still show", :aggregate_failures do
      create(:asset_sync_run, :completed, category: "stock", finished_at: 1.hour.ago)
      drifting_stock("GONE", -1.0)
      get "/screeners/oversold-stocks"
      expect(rows.map(&:first)).to eq(["DOWN DOWN Inc.", "GONE GONE Inc."])

      Asset.find_by_symbol("GONE").destroy!
      get "/screeners/oversold-stocks"
      expect(rows.map(&:first)).to eq(["DOWN DOWN Inc."])
      expect(response.body).to include("1 stock closed with a 14-day RSI below 30.")
    end
  end

  describe "a screen of the 200-day average" do
    let(:address) { "/screeners/stocks-crossing-above-200-day-moving-average" }

    before do
      { "ROSE" => [99, 104], "UNDER" => [98, 99] }.each do |symbol, (before, last)|
        stock = create(:stock, symbol: symbol, name: "#{symbol} Inc.", currency: "USD")
        seed_average_crossing(stock, before: before, last: last, on: session_date)
        stock.refresh_price_cache!
      end
    end

    it "says of a match only that its price has crossed back", :aggregate_failures do
      publish(live_quote("ROSE", price: 103.0, previous_close: 104.0))
      get address
      expect(rows).to eq([["ROSE ROSE Inc.", "100.02", "$103.00", "▼ -0.96%"]])
      expect(response.body).to include("During the session, “no longer a match” marks a stock whose price has crossed back.")

      publish(live_quote("ROSE", price: 99.0, previous_close: 104.0))
      expect(update(followed_address)).to include("live_price" => "$99.00", "value_now" => "no longer a match")
    end

    it "adds the stocks whose price crosses it during the session", :aggregate_failures do
      get address

      publish(live_quote("UNDER", price: 101.0, previous_close: 99.0))
      get followed_address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(new_matches).to include("Stocks above their 200-day average at the current price that closed below it.",
                                     "the stock that was closest", "UNDER UNDER Inc. 99.99 $101.00 ▲ +2.02%")
    end
  end

  describe "the screener's front page" do
    before { drifting_stock("FALL", -0.5) }

    it "asks for the prices of the list it opens on", :aggregate_failures do
      get "/screeners", headers: { "Sec-Fetch-Dest" => "document" }

      expect(rows.map(&:first)).to eq(["DOWN DOWN Inc.", "FALL FALL Inc."])
      expect(price_headers).to eq(["Price Close Dec 22"])
      expect(followed_address).to eq("/live-screen/oversold-stocks/preview?shared%5Blisted_state%5D=2026-12-22")
      expect(enqueued_jobs.map { |job| job["arguments"].first }).to eq([%w[DOWN FALL]])
    end

    it "shows each RSI at the current price, and refreshes it", :aggregate_failures do
      publish(live_quote("DOWN", price: 63.05, previous_close: 61.0), live_quote("FALL", price: 80.0, previous_close: 80.5))
      get "/screeners"
      expect(rows.map(&:second)).to eq(["0.00 Now 13.62", "0.00 Now 0.00"])
      expect(response.body).to include("During the session, the line under each RSI gives it at the current price.")

      publish(live_quote("DOWN", price: 67.0, previous_close: 61.0))
      get followed_address.sub("/live-screen", "/fr/live-screen"), headers: { "Accept" => "text/vnd.turbo-stream.html" }
      texts = response.parsed_body.css("turbo-stream").map { |stream| stream.at_css("template").text.squish }
      expect(texts).to include("67,00 $", "Actuel 31,58, hors critère", "80,00 $", "Actuel 0,00")
      expect(response.headers).to include("X-Next-Update" => "30", "X-Robots-Tag" => "noindex")
    end

    it "follows the list of another choice, and no more than it shows", :aggregate_failures do
      stub_const("Screeners::ReadyScreenPage::PREVIEW", 1)
      get "/screeners/overbought-stocks", headers: { "Turbo-Frame" => "ready_screen" }
      expect(rows.map(&:first)).to eq(["UP UP Inc."])
      expect(followed_address).to start_with("/live-screen/overbought-stocks/preview")

      publish(live_quote("DOWN", price: 60.0, previous_close: 61.0), live_quote("FALL", price: 80.0, previous_close: 80.5))
      get "/live-screen/oversold-stocks/preview", headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(response.body).to include("$60.00").and(satisfy { |body| body.exclude?("$80.00") })
    end

    it "has no list to follow for another screen" do
      get "/live-screen/nothing/preview"

      expect(response).to have_http_status(:not_found)
    end

    it "asks for nothing without a match", :aggregate_failures do
      Asset.where(symbol: %w[DOWN FALL UP]).destroy_all
      get "/screeners", headers: { "Sec-Fetch-Dest" => "document" }

      expect(followed_address).to be_nil
      expect(enqueued_jobs).to be_empty
    end
  end

  describe "a member's scan" do
    let(:user) { create(:user) }

    before { login_as(user, scope: :user) }

    it "shows the price and the change of the moment", :aggregate_failures do
      publish(live_quote("DOWN", price: 60.39, previous_close: 61.0, at: 10.minutes.ago))
      get "/screeners", params: oversold

      expect(price_headers).to eq(["Price Delayed"])
      expect(rows).to eq([["DOWN DOWN Inc.", "0.00 Now 0.00", "$60.39", "▼ -1.00%"]])
      expect(response.body).to include("Matches are those of the daily closes, up to Dec 22, 2026. During the session, the line under")
    end

    it "refreshes the values of the condition asked for", :aggregate_failures do
      get "/screeners", params: { **oversold, category: "stock", sort: "name" }
      publish(live_quote("DOWN", price: 67.0, previous_close: 61.0))
      address = followed_address

      expect(address).to start_with("/live-screen?category=stock&comparator=is_below").and include("&symbols=DOWN&threshold=30&shared")
      expect(update(address)).to include("value_now" => "Now 31.58, no longer a match")

      logout(:user)
      expect(update(address)).to eq("listed_state" => "Live", "live_price" => "$67.00", "live_change" => "▲ +9.84%", "value_now" => "")
    end

    it "keeps the day of the matches that it doesn't follow above them", :aggregate_failures do
      drifting_stock("FALL", -1.0)
      stub_const("LiveQuotes::PriceList::MOST", 1)
      get "/screeners", params: { **oversold, category: "stock" }
      expect(price_headers).to eq(["Price Close Dec 22"])

      publish(live_quote("DOWN", price: 60.0, previous_close: 61.0))
      expect(update(followed_address)).to include("live_price" => "$60.00 Live").and(satisfy { |answer| answer.exclude?("listed_state") })
    end

    it "takes a crossing of the last close as its level", :aggregate_failures do
      criteria = ScreenerCriteria.new(oversold.merge(comparator: "crosses_below"))
      ScreenerUsage.record!(user, Screeners::Fingerprint.for(condition: criteria, category: "stock"))
      get "/screeners"
      address = live_screen_path(**oversold, comparator: "crosses_below", category: "stock", symbols: "DOWN")

      publish(live_quote("DOWN", price: 60.0, previous_close: 61.0))
      expect(update(address)).to include("value_now" => "Now 0.00")
      publish(live_quote("DOWN", price: 67.0, previous_close: 61.0))
      expect(update(address)).to include("value_now" => "Now 31.58, no longer a match")
    end

    it "keeps to the closes for an indicator that needs the whole day", :aggregate_failures do
      publish(live_quote("DOWN", price: 60.39, previous_close: 61.0))
      get "/screeners", params: { indicator_kind: "mfi", period: 14, output: "value", comparator: "is_below", threshold: 50, category: "stock" }

      expect(response.body).to include("Matches and values are those of the daily closes, up to Dec 22, 2026.")
      expect(rows.map(&:second)).to eq(["0.00"])
      expect(update(followed_address).keys).to eq(%w[listed_state live_price live_change value_now])
    end

    it "reads the day's high and low for an indicator that needs them", :aggregate_failures do
      publish(live_quote("DOWN", price: 60.0, previous_close: 61.0, low: 59.0, high: 95.0))
      get "/screeners", params: { indicator_kind: "williams_r", period: 14, output: "value", comparator: "is_below", threshold: -80, category: "stock" }

      expect(update(followed_address)["value_now"]).to eq("Now -97.83")
    end

    it "promises no such value to assets without a day's high and low", :aggregate_failures do
      euro = create(:foreign_exchange, symbol: "EURUSD=X")
      seed_asset_values(euro, Array.new(40) { |i| session_date - (39 - i) }) { |_date, i| { close: 1.4 - (i * 0.01), low: 1.0, high: 1.5 } }
      notes = %w[williams_r rsi].map do |kind|
        get "/screeners", params: { indicator_kind: kind, period: 14, output: "value", comparator: "is_below", threshold: 40, category: "foreign_exchange" }
        response.parsed_body.at_css(".screener-results").text.squish
      end

      expect(notes.first).to include("Matches and values are those of the daily closes")
      expect(notes.last).to include("the line under each value gives it at the current price")
    end

    it "only gives the values of a scan already run", :aggregate_failures do
      publish(live_quote("DOWN", price: 60.39, previous_close: 61.0))
      get "/screeners", params: { **oversold, category: "stock" }
      expect(update(followed_address)["value_now"]).to eq("Now 0.00")

      expect(update(live_screen_path(**oversold, threshold: 31, symbols: "DOWN"))["value_now"]).to eq("")
      expect(update(live_screen_path(**oversold, period: 0, symbols: "DOWN"))["value_now"]).to eq("")
      expect(ScreenerUsage.count).to eq(1)

      user.update!(plan: :pro)
      expect(update(live_screen_path(**oversold, threshold: 31, symbols: "DOWN"))["value_now"]).to eq("Now 0.00")
    end

    it "keeps the settings of an indicator in the address it refreshes" do
      supertrend = { indicator_kind: "supertrend", output: "value", comparator: "is_above", threshold: 0 }
      get "/screeners", params: { **supertrend, category: "stock", params: { atr_period: 5, multiplier: 2 } }

      expect(Rack::Utils.parse_nested_query(URI(followed_address).query)["params"]).to eq("atr_period" => "5", "multiplier" => "2")
    end

    it "adds those that come to match during the session, for any condition", :aggregate_failures do
      last_close = undecided_stock("LATE").current_price
      get "/screeners", params: { **oversold, comparator: "crosses_above", threshold: 60, category: "stock" }
      address = followed_address
      expect(rows).to be_empty
      expect(Rack::Utils.parse_query(URI(address).query)).to include("near" => "LATE", "symbols" => "")
      expect(new_matches).to eq("While their markets are open, the new assets that meet your condition appear here.")

      publish(live_quote("LATE", price: last_close + 1, previous_close: last_close))
      get address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(new_matches).to include("we check every five minutes the one that was closest", "None at the moment.")

      publish(live_quote("LATE", price: last_close + 15, previous_close: last_close))
      get address, headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(new_matches).to match(/Price Live 1 day LATE LATE Inc\. 6\d\.\d\d \$#{last_close + 15}0 ▲/)

      get address.sub("threshold=", "threshold=1"), headers: { "Accept" => "text/vnd.turbo-stream.html" }
      expect(response.body).not_to include("new_matches")
    end

    it "asks for the prices of those near the condition without any match", :aggregate_failures do
      undecided_stock("LATE")
      get "/screeners", params: { **oversold, comparator: "is_above", threshold: 60, category: "stock" }
      Asset.find_by_symbol("UP").destroy!
      address = followed_address.sub("symbols=UP", "symbols=")
      get address, headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(enqueued_jobs.sole["arguments"].first).to eq(%w[LATE])
      expect(response.headers["X-Next-Update"]).to eq("3")
    end

    it "reads no more of them from an address than a scan gives", :aggregate_failures do
      stub_const("Indicators::ScreenerScanService::NEAR", 1)
      undecided_stock("LATE")
      get "/screeners", params: { **oversold, category: "stock" }
      get "#{followed_address}&near=LATE,UP", headers: { "Accept" => "text/vnd.turbo-stream.html" }

      expect(enqueued_jobs.last["arguments"].first).to eq(%w[DOWN LATE])
    end

    it "keeps the closes once ranked by price", :aggregate_failures do
      publish(live_quote("DOWN", price: 60.39, previous_close: 61.0))
      get "/screeners", params: { **oversold, sort: "current_price" }

      expect(price_headers).to eq(["Price Close Dec 22"])
      expect(rows.sole[1..2]).to eq(["0.00", "$61.00"])
      expect(followed_address).to be_nil
    end
  end
end
