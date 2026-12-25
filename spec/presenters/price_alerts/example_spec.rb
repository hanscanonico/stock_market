# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlerts::Example do
  let(:start) { Date.new(2026, 9, 25) }

  # Each day trades from 2 under its close to 2 above it.
  def example(*closes)
    bars = closes.each_with_index.map { |close, index| [start + index, close - 2, close + 2, close] }
    described_class.new(asset: build_stubbed(:stock, symbol: "TSLA"), bars: bars)
  end

  def days(example) = example.levels.to_h { |level| [level.price, level.date && (level.date - start).to_i] }

  it "finds the first day whose prices reached each price, above the first close or below it", :aggregate_failures do
    reached = days(example(100, 110, 104, 120, 96, 80, 120))

    expect(reached).to include(102 => 1, 112 => 1, 114 => 3, 122 => 3)
    expect(reached).to include(98 => 4, 94 => 4, 92 => 5, 78 => 5)
  end

  it "goes one price beyond each end, which waits for its day" do
    expect(example(100, 109, 91).levels.values_at(0, 1, -2, -1).map { |level| [level.price, level.date.nil?] })
      .to eq([[88, true], [89, false], [111, false], [112, true]])
  end

  it "has about 25 round prices, whatever the share costs", :aggregate_failures do
    expect(example(100, 109, 91).step).to eq(1)
    expect(example(10, 13, 8).step).to eq(0.5)
    expect(example(1_000, 1_300, 900).step).to eq(20)
  end

  it "starts above zero for a share that was worth cents" do
    expect(example(2.25, 2.3, 6).levels.first.price).to eq(0.5)
  end

  it "has no email for the price of the first day, at which no alert can be set" do
    expect(days(example(100, 110, 90))).to include(100 => nil, 101 => 1, 99 => 2)
  end

  it "first shows a price whose email leaves about two thirds of the way" do
    rising = example(*(0..20).map { 100 + (it * 3) })

    expect(rising.shown).to have_attributes(across: 65.0, date: start + 13)
  end

  describe ".build" do
    def built(closes, asset_id: create(:stock).id)
      bars = closes.each_with_index.map { |close, index| [start + index, close, close, close] }
      allow(PriceAlerts::ExampleService).to receive(:call).and_return(PriceAlerts::ExampleService::Result.new(asset_id: asset_id, bars: bars))
      described_class.build
    end

    it "needs a round price reached since, and a share still there", :aggregate_failures do
      expect(built([4.8, 5.2])).to be_present
      expect(built([4.8, 4.85])).to be_nil
      expect(built([4.8, 5.2], asset_id: 0)).to be_nil
    end
  end

  it "draws the closes from left to right, within the prices of each day", :aggregate_failures do
    drawn = example(100, 109, 91)

    expect(drawn.line).to eq("0.0,50.0 50.0,12.5 100.0,87.5")
    expect(drawn.range).to eq("0.0,41.7 50.0,4.2 100.0,79.2 100.0,95.8 50.0,20.8 0.0,58.3")
  end
end
