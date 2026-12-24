# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::AverageCrossesService do
  subject(:result) { described_class.call(symbol: "^GSPC") }

  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(400) }
  # Flat, two steps up, a crash, a small rebound.
  let(:closes) { ([100] * 210) + ([110] * 60) + ([120] * 30) + ([50] * 60) + ([55] * 40) }

  def seed(dates, values)
    seed_asset_values(index, dates) { |_date, i| { open: values[i], close: values[i] } }
  end

  context "with a rise and then a crash" do
    before { seed(sessions, closes) }

    it "dates each cross at the first close that puts the 50-day average on the other side", :aggregate_failures do
      expect(result.crosses.map { |cross| [cross.date, cross.golden, cross.close] })
        .to eq([[sessions[210], true, 110], [sessions[310], false, 50]])
      expect(result.last_cross.date).to eq(sessions[310])
    end

    it "measures what followed 63, 126 and 252 sessions later, as far as it is known", :aggregate_failures do
      golden, death = result.crosses.map(&:changes)

      expect(golden).to match([be_within(0.001).of(9.091), be_within(0.001).of(-54.545), nil])
      expect(death).to match([be_within(0.001).of(10), nil, nil])
    end

    it "sums up what followed each kind of cross, and any day with both averages", :aggregate_failures do
      expect(result.first_date).to eq(sessions[199])
      expect(result.outcomes[:golden].map { |outcome| [outcome.rises, outcome.total] }).to eq([[1, 1], [0, 1], [0, 0]])
      expect(result.outcomes[:death].map(&:change)).to match([be_within(0.001).of(10), nil, nil])
      expect(result.outcomes[:any].map { |outcome| [outcome.rises, outcome.total] }).to eq([[75, 138], [0, 75], [0, 0]])
    end

    # 63 sessions on: 20% at best, 58.3% down at worst and 20.2% down on average.
    it "gives the median change of any day" do
      expect(result.outcomes[:any].map(&:change)).to match([be_within(0.001).of(9.091), be_within(0.001).of(-50), nil])
    end

    it "gives the gap between the two averages at the last close", :aggregate_failures do
      expect(result.gap).to be_within(0.001).of(-34.146)
      expect(result.as_of).to eq(sessions.last)
    end

    it "says what the gap would be after one more close" do
      known = described_class.call(symbol: "^GSPC")
      seed([sessions.last.next_weekday], [500])

      expect(known.gap_at(500.0)).to be_within(1e-6).of(described_class.call(symbol: "^GSPC").gap)
    end

    it "keeps the crosses of a year and the years after it", :aggregate_failures do
      expect(result.since(sessions[310].year).map(&:date)).to eq([sessions[310]])
      expect(result.since(sessions[210].year).size).to eq(2)
      expect(result.since(sessions[310].year + 1)).to be_empty
    end
  end

  it "never averages across a hole in the history" do
    seed(sessions.first(205), closes.first(205))
    seed(sessions.drop(205).map { |date| date + 1.year }, closes.drop(205))

    expect(result).to be_nil
  end

  it "has no answer without the asset, or before its first cross", :aggregate_failures do
    expect(described_class.call(symbol: "^NDX")).to be_nil

    seed(sessions.first(205), closes.first(205))
    expect(result).to be_nil
  end
end
