# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::DayChart do
  include_context "with live quotes"

  let(:opening) { Time.utc(2026, 12, 23, 14, 30) }
  let(:closing) { opening + 6.5.hours }

  def chart(prices, at: opening + (prices.size * 5).minutes, price: 105.0, from: opening, in_points: false, **)
    points = prices.each_with_index.map { |close, i| [(from + (i * 5).minutes).to_i, close] }
    described_class.new(live_quote("AAPL", price: price, at: at, points: points, opens_at: opening, closes_at: closing, **), points: in_points)
  end

  it "draws the prices over the whole session, and ends at the current one", :aggregate_failures do
    drawn = chart([100.0, 110.0, 90.0], at: opening + 3.25.hours, previous_close: 100.0)

    expect(drawn.line).to eq("0.0,50.0 3.8,0.0 7.7,100.0 150.0,25.0")
    expect(drawn).to have_attributes(previous_close_height: 50.0, first_price: 100.0)
    expect([drawn.starts_at, drawn.ends_at].map(&:to_s)).to eq(["2026-12-23 09:30:00 -0500", "2026-12-23 16:00:00 -0500"])
  end

  it "places each price in the box, with its time at the exchange" do
    drawn = chart([100.0, 110.0, 90.0], at: opening + 3.25.hours, previous_close: 100.0)

    expect(drawn.readings.map { |across, down, at, price| [across.round(1), down, at.strftime("%H:%M"), price] })
      .to eq([[0.0, 50.0, "09:30", 100.0], [1.3, 0.0, "09:35", 110.0], [2.6, 100.0, "09:40", 90.0], [50.0, 25.0, "12:45", 105.0]])
  end

  it "keeps the first price, the low and the high of every half-hour and the current price for a small chart", :aggregate_failures do
    drawn = chart([103.0, 104.0, 90.0, 105.0, 120.0, 110.0, 111.0, 113.0, 109.0, 112.0], price: 111.5)

    expect(drawn.sketch.split).to eq(drawn.line.split.values_at(0, 2, 4, 7, 8, 10))
    first_minutes = chart([100.0, 98.0], price: 102.0)
    expect(first_minutes.sketch).to eq(first_minutes.line)
  end

  it "keeps the previous close in the box" do
    expect(chart([101.0, 103.0, 102.0], price: 105.0, previous_close: 110.0)).to have_attributes(previous_close_height: 0.0)
  end

  it "changes as the figure beside it, in points for a rate", :aggregate_failures do
    expect(chart([4.5] * 3, price: 4.41, previous_close: 4.5).change).to eq(-2.0)
    expect(chart([4.5] * 3, price: 4.41, previous_close: 4.5, in_points: true).change).to eq(-0.09)
    expect(chart([5.0] * 3, price: 5.004, previous_close: 5.0, in_points: true).change).to eq(0)
  end

  it "keeps a calm day in the middle of its box, and fills it from a move of 0.4%", :aggregate_failures do
    calm = chart([5.0, 5.002, 4.998], price: 5.0, previous_close: 5.0)
    expect(calm.line.split.map { it.split(",").last }).to eq(%w[50.0 40.0 60.0 50.0])
    expect(calm).to have_attributes(previous_close_height: 50.0)

    expect(chart([100.0, 100.4, 100.1], price: 100.2, previous_close: 100.0).line.split.map { it.split(",").last }).to eq(%w[100.0 0.0 75.0 50.0])
  end

  it "leaves out points after the price it ends at" do
    expect(chart([100.0, 110.0, 90.0], at: opening + 6.minutes).line.split.size).to eq(3)
  end

  it "draws a price that hasn't moved" do
    expect(chart([100.0] * 3, price: 100.0, previous_close: 100.0).line).to end_with(",50.0")
  end

  # The source gives the last session's prices with the hours of the next one.
  it "draws the last session over its own hours before the opening" do
    last_session = chart([100.0, 101.0, 102.0], from: opening - 1.day, at: opening - 1.day + 6.5.hours)

    expect([last_session.starts_at, last_session.ends_at].map(&:to_s)).to eq(["2026-12-22 09:30:00 -0500", "2026-12-22 16:00:00 -0500"])
  end

  describe "#drawable?" do
    it "needs a few prices", :aggregate_failures do
      expect(chart([100.0, 101.0, 102.0])).to be_drawable
      expect(chart([100.0])).not_to be_drawable
      expect(chart([])).not_to be_drawable
    end

    it "stays once shown, though the source's last point can be the price itself", :aggregate_failures do
      expect(chart([100.0, 101.0, 102.0], at: opening + 9.minutes)).not_to be_drawable
      expect(chart([100.0, 101.0, 102.0], at: opening + 10.minutes)).to be_drawable
      expect(chart([100.0, 101.0, 102.0], at: opening + 11.minutes)).to be_drawable
    end

    it "is false for the prices of an earlier session" do
      expect(chart([100.0, 101.0, 102.0], from: opening - 1.day)).not_to be_drawable
    end
  end
end
