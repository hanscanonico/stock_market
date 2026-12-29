# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlerts::Example do
  let(:start) { Date.new(2026, 9, 25) }

  # Each day trades from 2 under its close to 2 above it.
  def example(*closes)
    bars = closes.each_with_index.map { |close, index| [start + index, close - 2, close + 2, close] }
    described_class.new(asset: build_stubbed(:stock, symbol: "TSLA"), bars: bars)
  end

  # Each day trades at its close alone.
  def calm(category, *closes)
    bars = closes.map(&:to_d).each_with_index.map { |close, index| [start + index, close, close, close] }
    described_class.new(asset: build_stubbed(category), bars: bars)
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

  it "has round prices for a coin of a cent and an index of thousands, down to the last decimal shown", :aggregate_failures do
    expect(calm(:crypto, 0.01, 0.013, 0.009).step).to be(0.0002)
    expect(calm(:index, 40_000, 52_000, 36_000).step).to be(500)
    expect(calm(:stock, 4.8, 4.85).step).to be(0.01)
    expect(calm(:crypto, 0.9985, 1.0015, 1.0004).step).to be(0.01)
  end

  it "ends beyond the prices reached, however they divide" do
    expect(calm(:commodity, 3.1, 4.1, 3.5).levels.last(2).map { |level| [level.price, level.date.nil?] }).to eq([[4.1, false], [4.15, true]])
  end

  it "starts above zero for a share that was worth cents" do
    expect(example(2.25, 2.3, 6).levels.first.price).to be(0.2)
  end

  it "has no email for the price of the first day, at which no alert can be set" do
    expect(days(example(100, 110, 90))).to include(100 => nil, 101 => 1, 99 => 2)
  end

  it "first shows a price whose email leaves about two thirds of the way" do
    rising = example(*(0..20).map { 100 + (it * 3) })

    expect(rising.shown).to have_attributes(across: 65.0, date: start + 13)
  end

  describe "on an asset" do
    before { stub_const("PriceAlerts::Example::SESSIONS", 3) }

    def share(*closes)
      create(:stock).tap do |stock|
        seed_asset_values(stock, closes.each_index.map { start + it }) do |_, i|
          { open: closes[i], close: closes[i], high: closes[i], low: closes[i] }
        end
      end
    end

    it "needs three months of prices, and a round one reached since", :aggregate_failures do
      expect(described_class.on(share(100, 104, 98)).start.close).to eq(100)
      expect(described_class.on(share(104, 98))).to be_nil
      expect(described_class.on(share(100, 100, 100))).to be_nil
    end

    it "takes the share that visitors know, if it is still there", :aggregate_failures do
      known = share(100, 104, 98)
      allow(PriceAlerts::KnownShareService).to receive(:call).and_return(known.id, 0, nil)

      expect(described_class.build.asset).to eq(known)
      expect(Array.new(2) { described_class.build }).to eq([nil, nil])
    end
  end

  it "draws the closes from left to right, within the prices of each day", :aggregate_failures do
    drawn = example(100, 109, 91)

    expect(drawn.line).to eq("0.0,50.0 50.0,12.5 100.0,87.5")
    expect(drawn.range).to eq("0.0,41.7 50.0,4.2 100.0,79.2 100.0,95.8 50.0,20.8 0.0,58.3")
  end
end
