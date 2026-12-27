# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Drawdowns" do
  include_context "with live quotes"

  let(:closes) { [100, 200, 90] }

  def seed(asset, first)
    seed_asset_values(asset, closes.each_index.map { |i| first + i }) { |_date, i| { close: closes[i] } }
  end

  before do
    seed(create(:stock, symbol: "IBM"), Date.new(2026, 12, 21))
    seed(create(:crypto, symbol: "BTC-USD"), Date.new(2026, 12, 21))
  end

  %w[IBM BTC-USD MSFT NOPE].each do |symbol|
    it "has no page for #{symbol}, whose falls weren't checked or have no price" do
      get "/drawdowns/#{symbol}"
      expect(response).to have_http_status(:not_found)
    end
  end

  it "follows the current price of the stock" do
    seed(create(:stock, symbol: "TSLA"), Date.new(2026, 12, 21))
    get "/drawdowns/TSLA"

    expect(response.parsed_body.at_css("#live_indexes")["data-live-quotes-url-value"]).to eq("/live-indexes?symbols=TSLA")
  end

  context "with prices older than the first day of the page" do
    # The record of March 27 holds until April 4, so the fall of April 3 doesn't start from a record.
    let(:closes) { [100, 200, 90, 95, 100, 110, 150, 190, 100, 210, 105, 220] }

    it "leaves out a fall already under way, and one from a high below an earlier record", :aggregate_failures do
      seed(create(:stock, symbol: "NFLX"), Date.new(2003, 3, 26))
      get "/drawdowns/NFLX"

      text = response.parsed_body.text.squish
      expect(text).to include("From Apr 1, 2003 to Apr 6, 2003.", "Since 2003, Netflix stock has closed 30% or more below its record once.", "The one that is over took")
      expect(text).to include("This page starts on Apr 1, 2003, because the prices before that day are missing or not precise enough.",
                              "A record is the highest close among all the prices we have.")
      expect(text).not_to include("isn't counted")
      expect(response.parsed_body.css("tbody th").map { |cell| cell.text.squish }).to eq(["Apr 4, 2003"])
      expect(response.parsed_body.at_css(".below-high-chart svg")["aria-label"]).to end_with("Deepest: 50.0%, on Apr 5, 2003.")
    end
  end

  it "keeps the fall that began on the first day on the market", :aggregate_failures do
    allow(self).to receive(:closes).and_return([100, 50, 120])
    seed(create(:stock, symbol: "META"), Date.new(2012, 5, 18))
    get "/drawdowns/META"

    expect(response.parsed_body.css("tbody th").map { |cell| cell.text.squish }).to eq(["May 18, 2012"])
    expect(response.parsed_body.text.squish).to include("Our prices start on its first day on the market, May 18, 2012.")
  end

  it "starts Airbus once it had passed its high of 2000, which our prices lack", :aggregate_failures do
    airbus = create(:stock, symbol: "AIR.PA", currency: "EUR")
    seed(airbus, Date.new(2001, 9, 3))
    get "/drawdowns/AIR.PA"
    expect(response).to have_http_status(:not_found)

    allow(self).to receive(:closes).and_return([200, 250, 100])
    seed(airbus, Date.new(2006, 3, 23))
    get "/drawdowns/AIR.PA"
    expect(response.parsed_body.css("tbody th").map { |cell| cell.text.squish }).to eq(["Mar 24, 2006"])
    expect(response.parsed_body.text.squish).to include("This page starts on Jan 2, 2006. We have prices since Sep 3, 2001, but")
    expect(response.parsed_body.text.squish).not_to include("isn't counted", "not precise enough")
  end
end
