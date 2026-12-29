# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Assets asked for through MCP" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:token) { token_of(create(:user)) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before { travel_to Time.utc(2026, 12, 23, 17) }

  # A close each weekday, one more each time, up to 341 on December 22.
  def give_closes(asset, days: 420)
    dates = ((Date.new(2026, 12, 22) - days)..Date.new(2026, 12, 22)).select(&:on_weekday?)
    seed_asset_values(asset, dates) { |_date, index| { close: 341 - (dates.size - 1 - index) } }
  end

  describe "search_assets" do
    before { give_closes(apple, days: 3) }

    it "finds an asset by name or symbol, with the date of its price", :aggregate_failures do
      %w[apple AAPL].each do |query|
        expect(ask("search_assets", query: query)["assets"].sole)
          .to include("symbol" => "AAPL", "name" => "Apple Inc.", "category" => "stock", "currency" => "USD",
                      "price" => 341.0, "price_is" => "last daily close", "as_of" => "2026-12-22")
      end
    end

    it "suggests the closest names to a search that finds nothing" do
      expect(ask("search_assets", query: "aplpe"))
        .to match("assets" => [], "did_you_mean" => [a_hash_including("symbol" => "AAPL")])
    end

    it "finds nothing under a name that can't be one" do
      expect(ask("search_assets", query: "\0")).to eq("assets" => [])
    end
  end

  describe "get_asset" do
    it "gives the last close with its date, its change, its year and its returns", :aggregate_failures do
      give_closes(apple)
      asset = ask("get_asset", symbol: "aapl")

      expect(asset).to include("symbol" => "AAPL", "price" => 341.0, "price_is" => "last daily close", "as_of" => "2026-12-22",
                               "change_percent" => 0.29, "page" => "http://www.example.com/instruments/AAPL")
      expect(asset["one_year_range"]).to eq("from" => "2025-12-22", "to" => "2026-12-22", "low" => 80.0, "high" => 341.0, "below_high_percent" => 0.0)
      expect(asset["returns"].first).to eq("period" => "1W", "from" => "2026-12-16", "change_percent" => 1.19)
      expect(asset["returns"].pluck("period")).to eq(%w[1W 1M 3M 6M YTD 1Y])
    end

    it "says whether its returns count dividends, for what pays some" do
      given = [create(:index, symbol: "^GSPC"), create(:etf, symbol: "SPY"), create(:crypto, symbol: "BTC-USD")].map do |asset|
        give_closes(asset, days: 10)
        ask("get_asset", symbol: asset.symbol)["dividends"]
      end

      expect(given).to eq(["left out", "reinvested", nil])
    end

    it "speaks of points for a rate, which has no currency", :aggregate_failures do
      rate = create(:interest_rate, symbol: "^TNX")
      seed_asset_values(rate, [Date.new(2026, 12, 21), Date.new(2026, 12, 22)]) { |_date, index| { close: 4.1 + (index / 10.0) } }
      asset = ask("get_asset", symbol: "^TNX")

      expect(asset).to include("unit" => "percent", "price" => 4.2, "change_points" => 0.1)
      expect(asset.keys).not_to include("currency", "change_percent")
    end

    it "says how much of a commodity its price buys" do
      copper = create(:commodity, symbol: "HG=F", currency: "USD")
      give_closes(copper, days: 3)

      expect(ask("get_asset", symbol: "HG=F")).to include("currency" => "USD", "per" => "pound")
    end

    context "with current quotes" do
      include_context "with live quotes"

      before { give_closes(apple) }

      it "gives the price of the session under way, at its time", :aggregate_failures do
        publish(live_quote("AAPL", price: 352.0, previous_close: 341.0, at: Time.utc(2026, 12, 23, 16, 59)))

        expect(ask("get_asset", symbol: "AAPL"))
          .to include("price" => 352.0, "price_is" => "during the session", "as_of" => "2026-12-23T11:59:00-05:00", "change_percent" => 3.23)
      end

      it "asks a worker for one it doesn't have, waits for it, and falls back on the close", :aggregate_failures do
        stub_const("Assistant::NewestPrices::LONGEST_WAIT", 0.01.seconds)

        expect(ask("get_asset", symbol: "AAPL")).to include("price" => 341.0, "as_of" => "2026-12-22")
        expect(enqueued_jobs.map { |job| [job["job_class"], job["arguments"].first] }).to eq([["RefreshLiveQuotesJob", ["AAPL"]]])
      end

      it "doesn't wait while two others do, which would leave the site no thread", :aggregate_failures do
        allow(LiveQuotes::Board).to receive(:on_its_way?).and_call_original
        Assistant::NewestPrices::WAITERS.acquire(2)

        expect(ask("get_asset", symbol: "AAPL")).to include("price" => 341.0)
        expect(LiveQuotes::Board).to have_received(:on_its_way?).once
      ensure
        Assistant::NewestPrices::WAITERS.release(2)
      end

      it "leaves the pages their share of the requests" do
        20.times { LiveQuotes::Board.request_allowed? }
        ask("get_asset", symbol: "AAPL")

        expect(enqueued_jobs).to be_empty
      end

      it "asks for one without waiting, for an answer that isn't about the price", :aggregate_failures do
        allow(LiveQuotes::Board).to receive(:on_its_way?).and_call_original
        ask("search_assets", query: "apple")
        ask("add_to_watchlist", symbol: "AAPL")

        expect(LiveQuotes::Board).not_to have_received(:on_its_way?)
        expect(enqueued_jobs.sole["arguments"].first).to eq(%w[AAPL])
      end
    end
  end

  describe "a symbol we don't have" do
    before { give_closes(apple, days: 3) }

    it "gets a sentence with the closest ones, not an error", :aggregate_failures do
      result = call_tool("get_asset", token: token, symbol: "APLE")

      expect(result["isError"]).to be(false)
      expect(result["content"].sole["text"])
        .to eq('VantageLedger has no asset with the symbol "APLE". The closest: AAPL (Apple Inc.). search_assets finds a symbol from a name.')
    end

    it "gets one without a suggestion if nothing is close" do
      expect(ask("get_price_history", symbol: "ZZZZ\0"))
        .to eq('VantageLedger has no asset with the symbol "ZZZZ". search_assets finds a symbol from a name.')
    end
  end

  describe "get_price_history" do
    before { give_closes(apple) }

    it "gives three months of dated closes unless told otherwise", :aggregate_failures do
      history = ask("get_price_history", symbol: "AAPL")

      expect(history).to include("symbol" => "AAPL", "currency" => "USD", "from" => "2026-09-23", "to" => "2026-12-23")
      expect(history["closes"].last).to eq(["2026-12-22", 341.0])
      expect(history["closes"].first.first).to eq("2026-09-23")
    end

    it "gives the days asked for" do
      expect(ask("get_price_history", symbol: "AAPL", from: "2026-12-17", to: "2026-12-21")["closes"])
        .to eq([["2026-12-17", 338.0], ["2026-12-18", 339.0], ["2026-12-21", 340.0]])
    end

    it "goes back one year at most, and says so", :aggregate_failures do
      history = ask("get_price_history", symbol: "AAPL", from: "2020-01-01")

      expect(history["from"]).to eq("2025-12-23")
      expect(history["closes"].first.first).to eq("2025-12-23")
      expect(history["note"]).to eq("Daily closes go back one year at most, to 2025-12-23. get_performance measures older periods.")
      expect(ask("get_price_history", symbol: "AAPL", from: "2020-01-01", to: "2020-02-01"))
        .to eq("Daily closes go back one year at most, to 2025-12-23. get_performance measures older periods.")
    end

    it "says which date it couldn't read", :aggregate_failures do
      expect(ask("get_price_history", symbol: "AAPL", from: "last week")).to eq('"last week" is not a date such as 2026-12-23.')
      expect(["+9999999-01-01", "2026-02-30", "2026-01-01#{'0' * 200}"].map { |date| ask("get_price_history", symbol: "AAPL", to: date) })
        .to all(end_with("is not a date such as 2026-12-23."))
    end

    it "refuses a first day after the last one", :aggregate_failures do
      expect(refusal_of("get_price_history", symbol: "AAPL", from: "2026-12-21", to: "2026-12-17"))
        .to eq("The first day, 2026-12-21, is after the last one, 2026-12-17.")
      expect(refusal_of("get_price_history", symbol: "AAPL", from: "2027-01-04"))
        .to eq("The first day, 2027-01-04, is after the last one, 2026-12-23.")
    end

    it "gives a single day" do
      expect(ask("get_price_history", symbol: "AAPL", from: "2026-12-21", to: "2026-12-21")["closes"]).to eq([["2026-12-21", 340.0]])
    end
  end

  describe "get_indicators" do
    before { give_closes(apple) }

    it "gives the usual ones, each with the day it was read on", :aggregate_failures do
      answer = ask("get_indicators", symbol: "AAPL")

      expect(answer["indicators"].map { |row| row.values_at("indicator", "period") }).to eq([["rsi", 14], ["sma", 50], ["sma", 200], ["macd", nil]])
      expect(answer["indicators"].pluck("as_of").uniq).to eq(["2026-12-22"])
      expect(answer["indicators"].second["values"]).to eq("value" => 316.5)
      expect(answer["indicators"].last["values"].keys).to include("macd", "signal")
    end

    it "reads the ones asked for, with their period or the usual one" do
      expect(ask("get_indicators", symbol: "AAPL", indicators: [{ kind: "sma", period: 20 }, { kind: "ema" }])["indicators"]
        .map { |row| row.values_at("indicator", "name", "period") }).to eq([["sma", "SMA", 20], ["ema", "EMA", 50]])
    end

    it "says which periods an indicator takes" do
      expect(ask("get_indicators", symbol: "AAPL", indicators: [{ kind: "rsi", period: 900 }])).to match(/\ARSI takes a period from 2 to \d+\.\z/)
    end

    it "says that an asset is too young for one" do
      young = create(:stock, symbol: "NEW")
      give_closes(young, days: 5)

      expect(ask("get_indicators", symbol: "NEW", indicators: [{ kind: "sma", period: 200 }])["indicators"].sole)
        .to eq("indicator" => "sma", "name" => "SMA", "period" => 200, "values" => { "value" => nil }, "as_of" => "2026-12-22", "note" => "Not enough history")
    end
  end

  describe "compare_assets" do
    it "gives the same figures for each, and names the symbols it doesn't know", :aggregate_failures do
      give_closes(apple)
      give_closes(create(:stock, symbol: "MSFT", name: "Microsoft"))
      answer = ask("compare_assets", symbols: %w[MSFT aapl NOPE MSFT])

      expect(answer["assets"].pluck("symbol")).to eq(%w[MSFT AAPL])
      expect(answer["assets"].map { |asset| asset["returns"].first["change_percent"] }).to eq([1.19, 1.19])
      expect(answer["unknown_symbols"]).to eq(["NOPE"])
    end

    it "needs two assets it knows" do
      give_closes(apple, days: 3)

      expect(ask("compare_assets", symbols: %w[AAPL NOPE])).to include('no asset with the symbol "NOPE"')
    end
  end
end
