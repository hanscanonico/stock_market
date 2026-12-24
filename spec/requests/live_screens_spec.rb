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

  # From 100, by +step+ a day: a year's low at 61 or high at 139.
  def drifting_stock(symbol, step)
    stock = create(:stock, symbol: symbol, name: "#{symbol} Inc.", currency: "USD")
    dates = Array.new(40) { |i| session_date - (39 - i) }
    seed_asset_values(stock, dates) { |_date, i| { close: 100.0 + (step * i) } }
    stock.refresh_price_cache!
  end

  def rows
    response.parsed_body.css("tbody tr").map do |row|
      row.css(".asset-table-phone-details").remove
      row.css("td").map { |cell| cell.text.squish }
    end
  end

  def followed = response.parsed_body.at_css("#live_list")&.[]("data-live-quotes-url-value")

  describe "a ready-made screen" do
    it "shows the price of the moment beside the RSI of the last close", :aggregate_failures do
      publish(live_quote("DOWN", price: 63.05, previous_close: 61.0))
      get "/screeners/oversold-stocks"

      expect(rows).to eq([["DOWN", "DOWN Inc.", "0.00", "$63.05 Live", "▲ +3.36%"]])
      expect(followed).to eq("/live-prices?symbols=DOWN")
      expect(response.body).to include("US stocks at the close of Dec 22, 2026. Prices follow the markets while they are open.")
    end

    it "counts only the matches it can still show", :aggregate_failures do
      gone = Screeners::ReadyScreensService::Match.new(symbol: "GONE", name: "Gone Inc.", value: 12.0)
      result = Screeners::ReadyScreensService.call
      matches = result.matches.merge("oversold-stocks" => [gone, *result.matches["oversold-stocks"]])
      allow(Screeners::ReadyScreensService).to receive(:call).and_return(result.with(matches: matches))
      get "/screeners/oversold-stocks"

      expect(rows.map(&:first)).to eq(["DOWN"])
      expect(response.body).to include("1 stock closed with a 14-day RSI below 30.")
    end

    it "keeps the closes with the feature switched off", :aggregate_failures do
      Flipper.disable(:live_quotes)
      get "/fr/screeners/oversold-stocks"

      expect(rows.sole.last(2)).to eq(["$61.00 Clôture 22 décembre 2026", "▼ -1.61%"])
      expect(followed).to be_nil
      expect(response.body).to include("Actions américaines à la clôture du 22 décembre 2026.")
    end
  end

  it "follows both ready-made screens of the screener's front page together", :aggregate_failures do
    get "/screeners", headers: { "Sec-Fetch-Dest" => "document" }

    expect(rows.map(&:first)).to eq(%w[DOWN UP])
    expect(followed).to eq("/live-prices?symbols=DOWN%2CUP")
    expect(enqueued_jobs.map { |job| job["arguments"].first }).to eq([%w[DOWN UP]])
  end

  describe "a member's scan" do
    before { login_as(create(:user), scope: :user) }

    it "shows the price and the change of the moment", :aggregate_failures do
      publish(live_quote("DOWN", price: 60.39, previous_close: 61.0, at: 10.minutes.ago))
      get "/screeners", params: oversold

      expect(rows).to eq([["DOWN", "DOWN Inc.", "Stocks", "0.0", "$60.39 Delayed", "▼ -1.00%"]])
      expect(followed).to eq("/live-prices?symbols=DOWN")
      expect(response.body).to include("Matches and values are those of the last close.")
    end

    it "keeps the closes once ranked by price", :aggregate_failures do
      publish(live_quote("DOWN", price: 60.39, previous_close: 61.0))
      get "/screeners", params: { **oversold, sort: "current_price" }

      expect(rows.sole[4]).to eq("$61.00 Close Dec 22, 2026")
      expect(followed).to be_nil
    end
  end
end
