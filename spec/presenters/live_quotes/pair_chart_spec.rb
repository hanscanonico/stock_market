# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::PairChart do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:opening) { Time.utc(2026, 12, 23, 14, 30) }

  before { travel_to(opening + 3.25.hours) }

  # Prices every five minutes from the opening, then the current one.
  def live(symbol, *prices, price:, previous_close: 100.0, at: Time.current, from: opening, points: nil, **)
    points ||= prices.each_with_index.map { |close, i| [(from + (i * 5).minutes).to_i, close] }
    quote = live_quote(symbol, price: price, previous_close: previous_close, at: at, points: points,
                               opens_at: opening, closes_at: opening + 6.5.hours, **)
    LiveQuotes::InstrumentPrice.new(asset: asset(symbol), quote: quote)
  end

  def asset(symbol)
    Asset.find_by(symbol: symbol) || create(:stock, symbol: symbol, current_price: 100, current_price_date: Date.new(2026, 12, 22))
  end

  def unquoted(symbol) = LiveQuotes::InstrumentPrice.new(asset: asset(symbol), quote: nil)
  def pair(*prices) = described_class.new(prices)

  it "draws the change of each since its own previous close, on one scale", :aggregate_failures do
    chart = pair(live("NVDA", 101.0, 103.0, 102.0, price: 102.0), live("AMD", 198.0, 194.0, 198.0, price: 196.0, previous_close: 200.0))

    expect(chart).to be_drawable
    expect(chart.lines.map(&:symbol)).to eq(%w[NVDA AMD])
    expect(chart.lines.map(&:change)).to eq([2.0, -2.0])
    expect(chart.lines.map(&:points)).to eq(["0.0,33.3 3.8,0.0 7.7,16.7 150.0,16.7", "0.0,66.7 3.8,100.0 7.7,66.7 150.0,83.3"])
    expect(chart.previous_close_height).to eq(50.0)
    expect([chart.starts_at, chart.ends_at].map { it.strftime("%F %H:%M") }).to eq(["2026-12-23 09:30", "2026-12-23 16:00"])
  end

  it "makes a calm day look calm" do
    chart = pair(live("NVDA", 100.0, 100.0, 100.0, price: 100.1), live("AMD", 100.0, 100.0, 100.0, price: 100.0))

    expect(chart.lines.first.points).to end_with(" 150.0,37.5")
  end

  it "keeps the previous close in the box of two shares that rose" do
    chart = pair(live("NVDA", 101.0, 103.0, 102.0, price: 104.0), live("AMD", 102.0, 102.0, 102.0, price: 103.0))

    expect(chart.previous_close_height).to eq(100.0)
  end

  it "gives no change to a share that hasn't traded yet" do
    late = live("AMD", 99.0, 98.0, 98.0, price: 97.0, from: opening + 5.minutes)
    chart = pair(live("NVDA", 101.0, 103.0, 102.0, price: 104.0), late)

    expect(chart.readings.first(2).map(&:last)).to eq([[1.0, nil], [3.0, -1.0]])
  end

  describe "the names at the end of the lines" do
    def lines(first, second) = pair(live("NVDA", 104.0, 100.0, 100.0, price: first), live("AMD", 100.0, 100.0, 100.0, price: second)).lines
    def heights(...) = lines(...).map(&:label_height)

    it "stand where the lines end, or one above the other if these are too close", :aggregate_failures do
      expect(heights(103.0, 101.0)).to eq([25.0, 75.0])
      expect(heights(102.2, 101.8)).to eq([38.0, 62.0])
      expect(heights(101.8, 102.2)).to eq([62.0, 38.0])
      expect(heights(100.1, 100.0)).to eq([64, 88])
    end

    it "stay inside the box" do
      expect(heights(104.0, 100.0)).to eq([12, 88])
    end

    it "leave the marks on the lines" do
      expect(lines(102.2, 101.8).map { [it.end_across, it.end_height] }).to eq([[50.0, 45.0], [50.0, 55.0]])
    end

    it "stand beside the newest price, past the end of a share that stopped trading", :aggregate_failures do
      chart = pair(live("NVDA", 104.0, 100.0, 100.0, price: 103.0), live("AMD", 100.0, 100.0, 100.0, price: 101.0, at: opening + 39.minutes))

      expect(chart.lines.map(&:end_across)).to eq([50.0, 10.0])
      expect(chart.names_across).to eq(50.0)
    end
  end

  it "gives both changes at each moment, the last known for a share that stopped trading", :aggregate_failures do
    chart = pair(live("NVDA", 101.0, 103.0, 102.0, price: 104.0), live("AMD", 99.0, 98.0, 98.0, price: 97.0, at: opening + 15.minutes))

    expect(chart.readings.map { |across, at, changes| [across, at.strftime("%H:%M"), changes] })
      .to eq([[0.0, "09:30", [1.0, -1.0]], [3.8 / 3, "09:35", [3.0, -2.0]], [7.7 / 3, "09:40", [2.0, -2.0]],
              [11.5 / 3, "09:45", [2.0, -3.0]], [50.0, "12:45", [4.0, -3.0]]])
  end

  it "leaves out two shares that last traded on different days", :aggregate_failures do
    yesterday = opening - 1.day
    halted = live("AMD", 99.0, 98.0, 98.0, price: 97.0, from: yesterday, at: yesterday + 6.hours)
    halted.asset.update!(current_price_date: Date.new(2026, 12, 21))
    chart = pair(live("NVDA", 101.0, 103.0, 102.0, price: 104.0), halted)

    expect(halted.day_chart).to be_present
    expect(chart).to have_attributes(drawable?: false, expected?: false, awaited?: false)
  end

  describe "without a chart" do
    let(:nvda) { live("NVDA", 101.0, 103.0, 102.0, price: 104.0) }

    it "waits for the source's answer" do
      expect(pair(nvda, unquoted("AMD"))).to have_attributes(drawable?: false, expected?: true, missing?: false, awaited?: true)
    end

    it "says that the lines start later in the first minutes" do
      travel_to(opening + 4.minutes)
      early = %w[NVDA AMD].map { |symbol| live(symbol, price: 101.0, points: []) }

      expect(pair(*early)).to have_attributes(drawable?: false, expected?: true, missing?: true, awaited?: false)
    end

    it "keeps no room for a share the source doesn't know, nor without live prices", :aggregate_failures do
      amd = unquoted("AMD")
      LiveQuotes::Board.write([], asked: ["AMD"])
      expect(pair(nvda, amd).expected?).to be(false)

      Flipper.disable(:live_quotes)
      expect(pair(unquoted("MSFT"), unquoted("AAPL")).expected?).to be(false)
    end
  end
end
