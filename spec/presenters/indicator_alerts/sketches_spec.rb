# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlerts::Sketches do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:today) { Date.new(2026, 12, 23) }
  let(:asset) { create(:stock, symbol: "AAPL", currency: "USD") }
  let(:user) { create(:user, :pro) }

  # A Wednesday at noon in New York.
  before { travel_to(Time.utc(2026, 12, 23, 17)) }

  def seed(count, step: 1, asset: self.asset)
    seed_asset_values(asset, Array.new(count) { |i| today - count + i }) { |_, i| { close: 100 + (step * i) } }
  end

  def sketch(alert) = described_class.new([alert], LiveQuotes::PriceList.new([alert.asset])).of(alert)
  def price_alert(**) = create(:price_alert, user: user, asset: asset, **)
  def indicator_alert(**) = create(:indicator_alert, user: user, asset: asset, indicator_kind: "sma", period: 20, **)
  def points(line) = line.split.map { |point| point.split(",").map(&:to_i) }

  it "draws the closes up to the current price, beside the price waited for", :aggregate_failures do
    seed(30)
    publish(live_quote("AAPL", price: 150.0, previous_close: 129.0))
    drawn = sketch(price_alert(price: 200))

    expect(drawn.level).to eq(0)
    expect(points(drawn.lines.sole).values_at(0, -2, -1)).to eq([[0, 100], [290, 71], [300, 50]])
    expect(drawn.mark).to eq([100, 50])
  end

  it "marks on the line the day an alert went off, whatever splits have done to its price since", :aggregate_failures do
    seed(31)

    [115, 1150].each do |price|
      drawn = sketch(price_alert(price: price, active: false, reached_on: today - 16, reached_price: price))
      expect([drawn.level, drawn.mark, points(drawn.lines.sole).first]).to eq([nil, [50, 50], [0, 100]])
    end
  end

  it "draws an indicator beside its threshold", :aggregate_failures do
    seed(60)
    drawn = sketch(indicator_alert(threshold: 200))

    expect(drawn.lines.size).to eq(1)
    expect(drawn.level).to eq(0)
    # The first average is that of the first 20 closes.
    expect(points(drawn.lines.first).first).to eq([0, 100])
  end

  it "draws the price before the indicator that is compared with it" do
    seed(60)
    price, average = sketch(indicator_alert(threshold: nil, compare_kind: "price", compare_output: "value")).lines

    # The average follows, from the twentieth close on.
    expect([points(price).first, points(average).first]).to eq([[0, 100], [97, 84]])
  end

  it "makes a calm year look calm, for a price and its average alone", :aggregate_failures do
    seed(61, step: 0.01)

    expect(points(sketch(indicator_alert(threshold: nil, compare_kind: "price", compare_output: "value")).lines.first).values_at(0, -1))
      .to eq([[0, 65], [300, 35]])
    expect(points(sketch(indicator_alert(threshold: 100.095)).lines.first).values_at(0, -1)).to eq([[0, 100], [300, 0]])
  end

  it "goes back a year, with the closes that the first values need", :aggregate_failures do
    seed(600)
    # Of the 365 days up to yesterday, whose closes go from 335 to 699.
    average = sketch(indicator_alert(threshold: 325.5))

    expect([average.level, points(average.lines.sole).first]).to eq([100, [0, 100]])
    expect(sketch(price_alert(price: 335)).level).to eq(100)
  end

  it "goes back a year for each alert of a list, whatever the others need" do
    other = create(:stock)
    [asset, other].each { |each| seed(600, asset: each) }
    # The average of the 200 closes from 136 to 335.
    alerts = [indicator_alert(period: 200, threshold: 235.5), indicator_alert(asset: other, threshold: 325.5)]
    sketches = described_class.new(alerts, LiveQuotes::PriceList.new([asset, other]))

    expect(alerts.map { |alert| points(sketches.of(alert).lines.sole).first }).to eq([[0, 100], [0, 100]])
  end

  it "draws nothing without twenty values, or once the prices are old", :aggregate_failures do
    seed(19)
    expect(sketch(price_alert)).to be_nil

    seed(30)
    expect(sketch(price_alert)).to be_present
    expect(sketch(indicator_alert(threshold: 200))).to be_nil
    expect(sketch(indicator_alert(threshold: nil, compare_kind: "price", compare_output: "value"))).to be_nil
    asset.update_columns(current_price_date: today - 60)
    expect(sketch(price_alert)).to be_nil
  end

  it "reads the closes of every alert at once" do
    others = create_list(:stock, 3)
    [asset, *others].each { |each| seed(30, asset: each) }
    alerts = [price_alert, *others.map { |other| indicator_alert(asset: other, threshold: 200) }]
    sketches = described_class.new(alerts, LiveQuotes::PriceList.new(alerts.map(&:asset)))

    expect(count_queries { alerts.each { |alert| sketches.of(alert) } }).to eq(1)
  end
end
