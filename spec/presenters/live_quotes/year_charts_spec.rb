# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::YearCharts do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  before { travel_to Time.utc(2026, 12, 23, 18) }

  let(:days) { (Date.new(2025, 12, 1)..Date.new(2026, 12, 22)).select(&:on_weekday?) }

  # Closes at 100, but for the last one.
  def asset(type = :stock, symbol = "AAPL", first: 100, last: 120, dates: days, **)
    create(type, symbol: symbol, **).tap do |asset|
      seed_asset_values(asset, dates) { |date, _| { close: date == dates.last ? last : first, low: 0 } }
    end
  end

  def year(asset, charts = described_class.new([asset])) = charts.of(LiveQuotes::PriceList.new([asset]).prices.sole)

  describe "the return" do
    it "goes from the close of the same day a year earlier to the current price", :aggregate_failures do
      stock = asset
      expect(year(stock).change).to eq(20)

      publish(live_quote("AAPL", price: 126.0, previous_close: 120.0))
      expect(year(stock).change).to eq(26)
    end

    it "stays on the close until the night after a split" do
      stock = asset
      publish(live_quote("AAPL", price: 63.0, previous_close: 60.0))

      expect(year(stock).change).to eq(20)
    end

    it "is in points for a rate" do
      expect(year(asset(:interest_rate, "^TNX", first: 4.0, last: 4.25)).change).to eq(0.25)
    end

    it "is missing without a close from a year ago, or since", :aggregate_failures do
      expect(year(asset(:stock, "NEW", dates: days.last(100)))).to be_nil
      expect(year(asset(:stock, "OLD", dates: days.first(10)))).to be_nil
      expect(year(create(:stock, symbol: "EMPTY"))).to be_nil
    end
  end

  describe "the line" do
    it "holds one close a week, from a year ago to the current price", :aggregate_failures do
      line = year(asset).sketch.split

      expect(line.first).to eq("0,100")
      expect(line.last).to eq("300,0")
      expect(line.size).to eq(54)
      expect(year(asset(:stock, "MSFT")).previous_close_height).to eq(100.0)
    end

    it "looks flat for what hardly moves" do
      expect(year(asset(:foreign_exchange, "USDHKD=X", first: 7.80, last: 7.81)).sketch.split.map { it.split(",").last.to_i }).to all(be_between(45, 55))
    end
  end

  it "reads the closes of a whole list at once, and those of the lines only to draw them", :aggregate_failures do
    assets = %w[AAPL MSFT NVDA].map { |symbol| asset(:stock, symbol) }
    charts = described_class.new(assets)
    prices = LiveQuotes::PriceList.new(assets).prices

    expect(count_queries { prices.each { |live| charts.of(live).change } }).to eq(1)
    expect(count_queries { prices.each { |live| charts.of(live).sketch } }).to eq(1)
  end
end
