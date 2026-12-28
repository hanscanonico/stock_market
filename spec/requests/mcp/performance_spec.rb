# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A past period measured through MCP" do
  include ActiveSupport::Testing::TimeHelpers

  let(:token) { token_of(create(:user)) }

  before { travel_to Time.utc(2026, 12, 23, 17) }

  def trade(asset, closes)
    seed_asset_values(asset, closes.keys.map { Date.iso8601(it) }) { |date, _i| { close: closes[date.iso8601] } }
    asset
  end

  def measure(*symbols, **) = ask("get_performance", symbols: symbols, **)

  it "gives the closes at both ends, and what happened between them", :aggregate_failures do
    trade(create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD"),
          "2021-12-31" => 100, "2022-01-31" => 120, "2022-02-01" => 108, "2022-06-30" => 60, "2022-12-30" => 80, "2023-12-29" => 130,
          "2026-12-22" => 200.12345)
    answer = measure("aapl", from: "2021-12-31")

    expect(answer["assets"].sole).to eq(
      "symbol" => "AAPL", "name" => "Apple Inc.", "currency" => "USD", "dividends" => "reinvested",
      "from" => { "date" => "2021-12-31", "close" => 100.0 }, "to" => { "date" => "2026-12-22", "close" => 200.1235 },
      "change_percent" => 100.12, "change_percent_a_year" => 14.97,
      "highest" => { "date" => "2026-12-22", "close" => 200.1235 }, "lowest" => { "date" => "2022-06-30", "close" => 60.0 },
      "best_day" => { "date" => "2022-01-31", "percent" => 20.0 }, "worst_day" => { "date" => "2022-02-01", "percent" => -10.0 },
      "largest_fall" => { "percent" => -50.0, "from" => "2022-01-31", "to" => "2022-06-30", "back_on" => "2023-12-29" },
      "by_year" => { "2022" => -20.0, "2023" => 62.5 },
      "no_prices_between" => [%w[2022-02-01 2022-06-30], %w[2022-06-30 2022-12-30], %w[2022-12-30 2023-12-29], %w[2023-12-29 2026-12-22]]
    )
    expect(answer["note"]).to start_with("The closes of stocks and ETFs are adjusted for the splits and dividends since")
    expect(measure("AAPL", from: "2021-12-31", to: "2022-12-31")["assets"].sole["largest_fall"])
      .to eq("percent" => -50.0, "from" => "2022-01-31", "to" => "2022-06-30", "back_on" => "not by 2022-12-30")
  end

  it "measures up to five assets, each over its own prices, and names the symbols it doesn't know", :aggregate_failures do
    trade(create(:index, symbol: "^GSPC", name: "S&P 500"), "2022-12-30" => 100, "2023-01-31" => 110, "2023-02-13" => 99)
    trade(create(:crypto, symbol: "BTC-USD", name: "Bitcoin"), "2023-02-01" => 50, "2023-02-13" => 60)
    trade(create(:crypto, symbol: "OLD-USD"), "2019-05-06" => 50, "2019-05-07" => 60)
    answer = measure("^GSPC", "BTC-USD", "OLD-USD", "NOPE", from: "2022-12-31", to: "2023-02-15")
    index, bitcoin, old = answer["assets"]

    expect(index).to include("unit" => "points", "dividends" => "left out", "change_percent" => -1.0,
                             "by_month" => { "2023-01" => 10.0, "2023-02 up to 2023-02-13" => -10.0 })
    expect(bitcoin).to include("change_percent" => 20.0, "note" => "There is no close between the first day asked and 2023-02-01, where these figures start.")
    expect(bitcoin.keys).not_to include("dividends", "largest_fall", "by_year")
    expect(refusal_of("get_performance", symbols: %w[A B C D E F])).to include("symbols")
    expect(old).to eq("symbol" => "OLD-USD", "name" => Asset.find_by_symbol("OLD-USD").name, "currency" => "USD",
                      "note" => "There are no two closes to compare in this period. Ours run from 2019-05-06 to 2019-05-07.")
    expect(answer).to include("unknown_symbols" => ["NOPE"])
    expect(answer).not_to have_key("note")
  end

  it "says so of an asset without any close yet" do
    create(:crypto, symbol: "NEW-USD")

    expect(measure("NEW-USD")["assets"].sole).to include("symbol" => "NEW-USD", "note" => "We have no close of this asset yet.")
  end

  it "speaks of points for a rate" do
    trade(create(:interest_rate, symbol: "^TNX"), "2022-12-30" => 3.88, "2023-01-31" => 3.53)

    expect(measure("^TNX", from: "2022-12-31", to: "2023-01-31")["assets"].sole)
      .to include("unit" => "percent", "change_points" => -0.35, "by_month" => { "2023-01" => -0.35 })
  end

  it "takes the same day twice for that day alone" do
    trade(create(:stock, symbol: "TSLA"), "2020-03-13" => 40, "2020-03-16" => 30, "2020-03-17" => 31)

    expect(measure("TSLA", from: "2020-03-16", to: "2020-03-16")["assets"].sole)
      .to include("from" => { "date" => "2020-03-13", "close" => 40.0 }, "to" => { "date" => "2020-03-16", "close" => 30.0 }, "change_percent" => -25.0)
  end

  it "refuses dates it can't read or in the wrong order, and an asset it doesn't have", :aggregate_failures do
    trade(create(:stock, symbol: "TSLA"), "2020-03-13" => 40, "2020-03-16" => 30)

    expect(refusal_of("get_performance", symbols: ["TSLA"], from: "2020")).to eq('"2020" is not a date such as 2026-12-23.')
    expect(refusal_of("get_performance", symbols: ["TSLA"], from: "2020-03-16", to: "2020-03-13"))
      .to eq("The first day, 2020-03-16, is after the last one, 2020-03-13.")
    expect(refusal_of("get_performance", symbols: ["TSLA"], from: "2027-01-04")).to include("is after the last one, 2026-12-23.")
    expect(measure("NOPE")).to start_with('VantageLedger has no asset with the symbol "NOPE".')
  end
end
