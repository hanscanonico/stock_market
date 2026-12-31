# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An investment simulation through MCP" do
  include ActiveSupport::Testing::TimeHelpers

  let(:token) { token_of(create(:user)) }
  let(:plan) { { symbol: "AAPL", amount: 100, frequency: "monthly", from: "2026-09-01", to: "2026-11-30" } }

  # A close of 100 on every weekday until October, then of 200.
  def priced(symbol, **attributes)
    asset = create(:stock, symbol: symbol, name: "#{symbol} Inc.", **attributes)
    seed_asset_values(asset, (Date.new(2026, 8, 3)..Date.new(2026, 12, 22)).select(&:on_weekday?)) { |date, _| { close: date < Date.new(2026, 10, 1) ? 100 : 200 } }
    asset.refresh_price_cache!
  end

  before do
    travel_to Time.utc(2026, 12, 23, 9)
    priced("AAPL")
  end

  def ask(**) = answer_to("simulate_investment", token: token, **)

  it "gives what the amounts became, with the dates and no list of prices", :aggregate_failures do
    answer = ask(**plan)

    # One share in September, half a share in October and in November.
    expect(answer).to include("amount" => 100, "frequency" => "monthly", "from" => "2026-09-01", "to" => "2026-11-30")
    expect(answer["results"].sole).to include("symbol" => "AAPL", "currency" => "USD", "purchases" => 3, "total_invested" => 300.0, "final_value" => 400.0,
                                              "gain_percent" => 33.33, "price" => 200.0, "as_of" => "2026-11-30")
    expect(answer.to_json.size).to be < 700
  end

  it "gives what a single purchase became, at the price that was paid", :aggregate_failures do
    answer = ask(**plan, frequency: "once")

    expect(answer).to include("frequency" => "once", "from" => "2026-09-01")
    expect(answer["results"].sole).to include("first_purchase" => "2026-09-01", "purchases" => 1, "total_invested" => 100.0, "final_value" => 200.0,
                                              "gain_percent" => 100.0, "average_price_paid" => 100.0, "price" => 200.0)
    expect(answer).not_to have_key("note")
  end

  it "has to be told how often the amount is invested" do
    refused = mcp_request("tools/call", { name: "simulate_investment", arguments: plan.except(:frequency) }, token: token)

    expect(refused.to_json).to include("frequency")
  end

  it "compares two assets, the best first, and runs until today unless told otherwise", :aggregate_failures do
    priced("MSFT")
    Asset.find_by_symbol("MSFT").asset_values.where(date: Date.new(2026, 12, 22)).update_all(close: 300)
    answer = ask(symbol: "AAPL", amount: 100, frequency: "monthly", compare_with: "MSFT", from: "2026-09-01")

    expect(answer["results"].pluck("symbol")).to eq(%w[MSFT AAPL])
    expect(answer["results"].pluck("as_of")).to all(eq("2026-12-22"))
  end

  it "says why there is no second asset to compare with", :aggregate_failures do
    seed_asset_values(create(:stock, symbol: "LATE", name: "Late Inc."), (Date.new(2026, 12, 14)..Date.new(2026, 12, 22)).to_a)

    expect(ask(**plan, compare_with: "LATE")).to include("results" => [a_hash_including("symbol" => "AAPL")], "note" => a_string_including("no prices of LATE"))
    expect(ask(**plan, compare_with: "AAPL")["note"]).to include("different from the first")
    expect(ask(**plan)["note"]).not_to match(/no prices|different from/)
  end

  it "says what waiting for a fall would have changed" do
    expect(ask(**plan)["note"]).to eq("Waiting each time for a price 10% below the highest so far would have left you with 25.0% less. " \
                                      "The money that waits earns no interest here, and only closing prices count.")
  end

  it "passes on what the page says of the figures", :aggregate_failures do
    seed_asset_values(create(:index, symbol: "^GSPC", name: "S&P 500"), [Date.new(2026, 9, 1), Date.new(2026, 11, 30)]) { { close: 100 } }
    note = ask(**plan, compare_with: "^GSPC")["note"]

    expect(note).to eq("S&P 500: dividends are left out, as in the index itself, so its amounts are lower than those of a fund that reinvests them.")
  end

  it "ends at the last close of a stock that is gone, and says so", :aggregate_failures do
    seed_asset_values(create(:stock, symbol: "GONE"), (Date.new(2026, 9, 1)..Date.new(2026, 10, 30)).select(&:on_weekday?))
    answer = ask(**plan.except(:to), symbol: "GONE")

    expect(answer).to include("to" => "2026-10-30", "note" => a_string_including("The symbol GONE is no longer quoted."))
  end

  it "says what can't be simulated", :aggregate_failures do
    create(:interest_rate, symbol: "^TNX", name: "10-year yield")
    { { symbol: "^TNX" } => "10-year yield", { from: "2026-12-01" } => "The start date must be before the end date.", { from: "last year" } => "is not a date",
      { compare_with: "NOPE" } => 'no asset with the symbol "NOPE"', { from: "2020-01-01", to: "2020-02-01" } => "We have no prices for this asset in this period" }.each do |change, reason|
      expect(ask(**plan, **change)).to include(reason)
    end
  end
end
