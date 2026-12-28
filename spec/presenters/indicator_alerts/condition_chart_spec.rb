# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlerts::ConditionChart do
  let(:asset) { create(:stock) }
  let(:last_day) { Date.new(2026, 12, 22) }
  let(:closes) { 101 }
  let(:first_close) { 100 }

  # Up by one a day.
  before do
    seed_asset_values(asset, (0...closes).map { |ago| last_day - ago }.reverse) { |_date, i| { close: first_close + i } }
    asset.refresh_price_cache!
  end

  def side(kind, period = nil) = Indicators::IndicatorSpec.new(kind: kind, period: period, params: {}, output: "value")

  def chart(*specs, threshold: nil, met_on: [])
    described_class.new(asset: asset, specs: specs, threshold: threshold, met_on: met_on)
  end

  def roles(*specs) = chart(*specs).panes.map { |pane| pane.lines.map(&:role) }

  it "draws an indicator of the price's scale over it, and any other one under it", :aggregate_failures do
    expect(roles).to eq([%i[price]])
    expect(roles(side("sma", 5))).to eq([%i[price watched]])
    expect(roles(side("sma", 5), side("price"))).to eq([%i[price watched]])
    expect(roles(side("sma", 5), side("sma", 20))).to eq([%i[price watched compared]])
    expect(roles(side("rsi", 5))).to eq([%i[price], %i[watched]])
    expect(roles(side("sma", 5), side("rsi", 5))).to eq([%i[price], %i[watched compared]])
  end

  it "makes room for the number in the pane of the indicator", :aggregate_failures do
    over = chart(side("sma", 5), threshold: 300).panes.sole
    expect([over.level, over.extremes]).to eq([0.0, [100.0, 300.0]])

    price, rsi = chart(side("rsi", 5), threshold: 30).panes
    expect([price.level, price.extremes]).to eq([nil, [100.0, 200.0]])
    expect([rsi.level, rsi.extremes]).to eq([100.0, [30.0, 100.0]])
  end

  it "takes days in a row for one stretch, and gives no width to a day alone", :aggregate_failures do
    apart, in_a_row = [[90, 88], [80, 79, 78]].map { |days| days.map { |ago| last_day - ago } }

    expect(chart(met_on: apart + in_a_row).runs.map(&:to_h))
      .to eq([{ from: 30.0, width: 0.0 }, { from: 36.0, width: 0.0 }, { from: 60.0, width: 6.0 }])
    expect([apart, apart + in_a_row].map { |met_on| chart(met_on: met_on).stretches? }).to eq([false, true])
  end

  it "reads each day", :aggregate_failures do
    days = chart(side("sma", 5), met_on: [last_day]).days

    expect(days.first.to_h).to include(date: last_day - 100, across: 0.0, close: 100.0, sides: { side("sma", 5) => nil }, met: false)
    expect(days.last.to_h).to include(date: last_day, across: 100.0, close: 200.0, sides: { side("sma", 5) => 198.0 }, met: true)
  end

  context "with three closes" do
    let(:closes) { 3 }
    let(:first_close) { 10 }

    it "draws each line through the days that have a value" do
      expect(chart(side("sma", 2)).panes.sole.lines.map(&:points))
        .to eq(["0.0,100.0 150.0,50.0 300.0,0.0", "150.0,75.0 300.0,25.0"])
    end
  end

  context "with a price that rose by 1%" do
    let(:first_close) { 9_900 }

    it "draws it as calm, on half of the height" do
      expect(chart.panes.sole.lines.sole.points.split.values_at(0, -1)).to eq(["0.0,75.0", "300.0,25.0"])
    end
  end

  context "with a price in the tens of thousands" do
    let(:first_close) { 90_000 }

    it "still draws the number at the foot of the indicator's pane" do
      expect(chart(side("rsi", 5), threshold: 30).panes.last.level).to eq(100.0)
    end
  end

  context "with fewer closes than the indicator needs" do
    let(:closes) { described_class::FEWEST_CLOSES }

    it "draws the price alone", :aggregate_failures do
      expect(roles(side("rsi", 25))).to eq([%i[price]])
      expect(chart(side("rsi", 25), threshold: 30).panes.map(&:level)).to eq([nil])
      expect(roles(side("rsi", 25), side("rsi", 5))).to eq([%i[price], %i[watched compared]])
    end

    it "is still worth drawing" do
      expect(chart).to be_drawable
    end
  end

  context "with a few closes" do
    let(:closes) { described_class::FEWEST_CLOSES - 1 }

    it "isn't worth drawing" do
      expect(chart).not_to be_drawable
    end
  end
end
