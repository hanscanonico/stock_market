# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::RsiSignalsService do
  subject(:result) { described_class.call(symbol: "^GSPC") }

  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:sessions) { (Date.new(2024, 10, 3)..).lazy.select(&:on_weekday?).first(120) }

  def seed(closes)
    seed_asset_values(index, sessions.first(closes.size)) { |_date, i| { open: closes[i], close: closes[i] } }
  end

  # One step up and one down in turn keep the RSI at 50.
  def flat(count, around) = Array.new(count) { |i| around + (i % 2) }

  context "with two falls and a rise" do
    let(:closes) { flat(21, 100) + [90, 89, 88] + flat(40, 110) + [100, 90, 89] + (100..130).step(2).to_a }

    before { seed(closes) }

    it "keeps the first close below 30 of each fall", :aggregate_failures do
      expect(result.signals.map { |signal| [signal.date, signal.close] }).to eq([[sessions[21], 90], [sessions[65], 90]])
      expect(result.since(2025).map(&:date)).to eq([sessions[65]])
      expect(result.since(2024).size).to eq(2)
    end

    it "measures what followed 20 and 60 sessions later, as far as it is known", :aggregate_failures do
      first, second = result.signals.map(&:changes)

      expect(first).to match([be_within(0.001).of(23.333), be_within(0.001).of(((closes[81] / 90.0) - 1) * 100)])
      expect(second).to eq([nil, nil])
    end

    it "gives the last RSI, and the last day beyond one of the two lines", :aggregate_failures do
      expect(result).to have_attributes(as_of: sessions[closes.size - 1], value: be_within(0.001).of(75.832))
      expect(result.last_extreme).to have_attributes(date: sessions[closes.size - 1], oversold: false)
    end
  end

  it "waits for a close below 30, not at 30" do
    moves = ([1] * 3) + ([-1] * 7) + ([0] * 4) + [-1] # The first 14 changes put the RSI at 30 exactly.
    seed(moves.reduce([100]) { |closes, move| [*closes, closes.last + move] })

    expect(result.signals.map(&:date)).to eq([sessions[15]])
  end

  { 70 => 1, 30 => -1 }.each do |value, move|
    it "counts an RSI of exactly #{value} as between the lines" do
      moves = Array.new(7, move) + Array.new(3, -move) + Array.new(4, 0)
      seed(moves.reduce([100]) { |closes, change| [*closes, closes.last + change] })

      expect(result).to have_attributes(value: value, last_extreme: nil)
    end
  end

  it "starts again after a hole in the history" do
    seed(flat(21, 100) + [90, 89])
    seed_asset_values(index, sessions.last(20).map { |date| date + 60 }) { |_date, i| { close: 100 + (i % 2) } }

    expect(result).to have_attributes(signals: [], last_extreme: nil, value: be_within(5).of(50))
  end

  it "gives the last day below 30 once the RSI is back between the lines" do
    seed(flat(21, 100) + [90, 89] + flat(20, 94))

    expect(result.last_extreme).to have_attributes(date: sessions[22], oversold: true)
  end

  it "has no last day beyond the lines before one is crossed" do
    seed(flat(30, 100))

    expect(result).to have_attributes(signals: [], last_extreme: nil, value: be_within(5).of(50))
  end

  it "has no result before 15 closes, or without the asset", :aggregate_failures do
    expect(described_class.call(symbol: "^NDX")).to be_nil
    seed(flat(14, 100))
    expect(result).to be_nil
  end
end
