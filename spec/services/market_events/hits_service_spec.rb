# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketEvents::HitsService do
  let(:horizons) { MarketEvents::Horizons.new(week: 5, month: 21, quarter: 63, year: 252) }

  def found(slug, closes) = described_class.call(event: MarketEvent.find(slug), closes: closes.map(&:to_f), horizons: horizons)
  def hit_sessions(slug, closes) = found(slug, closes).hits.each_index.select { |session| found(slug, closes).hits[session] }

  describe "moves in a day" do
    let(:closes) { [100, 97, 100, 96.9, 100, 103, 106.2] }

    it "keeps the closes at least that far from the one before, from the second close", :aggregate_failures do
      expect(found("falls-3-percent-in-a-day", closes).first).to eq(1)
      expect(hit_sessions("falls-3-percent-in-a-day", closes)).to eq([1, 3])
      expect(hit_sessions("rises-3-percent-in-a-day", closes)).to eq([2, 4, 5, 6])
    end
  end

  describe "moves in a week" do
    # 10% down over five sessions on the sixth close, 9.9% on the seventh.
    let(:closes) { [100, 100, 100, 100, 100, 90, 90.1, 100] }

    it "measures each close against the one five sessions before", :aggregate_failures do
      expect(found("falls-10-percent-in-a-week", closes).first).to eq(5)
      expect(hit_sessions("falls-10-percent-in-a-week", closes)).to eq([5])
    end
  end

  describe "closes in a row" do
    let(:closes) { [10, 9, 8, 7, 6, 5, 5, 4, 3, 2, 1, 0.5, 0.4] }

    it "holds from the close that ends the fifth fall in a row, and a flat close breaks the run" do
      expect(hit_sessions("5-lower-closes-in-a-row", closes)).to eq([5, 11, 12])
    end

    it "counts rises apart, and a flat close breaks their run too", :aggregate_failures do
      expect(hit_sessions("5-higher-closes-in-a-row", closes)).to be_empty
      expect(hit_sessions("5-higher-closes-in-a-row", [1, 2, 3, 3, 4, 5, 6])).to be_empty
    end
  end

  describe "the RSI" do
    let(:closes) { [*Array.new(20) { |i| 100 + (i % 2) }, 95, 90, 85, 80, 75, 74, 73, 80, 90, 100] }

    it "keeps the close at which it goes under 30, as the oversold alert does", :aggregate_failures do
      values = Articles::RsiSignalsService.values(closes.map(&:to_f))
      under = values.each_index.select { |i| i.positive? && values[i - 1] && values[i - 1] >= 30 && values[i] < 30 }

      expect(found("rsi-under-30", closes).first).to eq(values.index(&:itself))
      expect(hit_sessions("rsi-under-30", closes)).to eq(under).and be_present
    end
  end

  describe "highs and lows of the year" do
    let(:closes) { [*Array.new(251) { 100 }, 100, 101, 100.5, 99.9] }

    it "needs a close beyond every other of the last 252 sessions", :aggregate_failures do
      expect(found("highest-close-in-a-year", closes).first).to eq(251)
      expect(hit_sessions("highest-close-in-a-year", closes)).to eq([252])
      expect(hit_sessions("lowest-close-in-a-year", closes)).to eq([254])
    end
  end

  describe "the 200-day average" do
    let(:closes) { [*Array.new(200) { 100 }, 101, 99, 99, 99.5, 101] }

    it "keeps the closes that move the price to the other side of its average", :aggregate_failures do
      expect(found("crosses-above-200-day-average", closes).first).to eq(199)
      expect(hit_sessions("crosses-above-200-day-average", closes)).to eq([200, 204])
      expect(hit_sessions("crosses-below-200-day-average", closes)).to eq([201])
    end
  end

  describe "golden and death crosses" do
    let(:closes) { ([100] * 210) + ([110] * 60) + ([120] * 30) + ([50] * 60) }

    it "finds the crosses of the 50-day and 200-day averages", :aggregate_failures do
      expect(hit_sessions("golden-cross", closes)).to eq([210])
      expect(hit_sessions("death-cross", closes)).to eq([310])
    end
  end

  it "leaves out an event that the closes are too few to show", :aggregate_failures do
    expect(found("golden-cross", [100] * 150).first).to be_nil
    expect(found("falls-3-percent-in-a-day", [100]).first).to be_nil
  end
end
