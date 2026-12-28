# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::DrawdownsService do
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^TEST", name: "Test Index") }
  let(:closes) do
    {
      Date.new(2020, 1, 2) => 100.0, Date.new(2020, 1, 3) => 120.0, Date.new(2020, 1, 6) => 90.0,
      Date.new(2020, 1, 7) => 60.0, Date.new(2020, 1, 8) => 125.0, Date.new(2020, 1, 9) => 115.0,
      Date.new(2020, 1, 10) => 100.0
    }
  end

  before do
    travel_to(Date.new(2020, 1, 11))
    seed_asset_values(index, closes.keys) { |date| { close: closes.fetch(date) } }
  end

  def episodes(threshold: 10)
    described_class.call(symbol: "^TEST", since: "2020-01-01", threshold: threshold).episodes
  end

  it "measures each decline from a record close to its lowest close" do
    first = episodes.first

    expect([first.peak_date, first.trough_date, first.depth.round(1)]).to eq([Date.new(2020, 1, 3), Date.new(2020, 1, 7), -50.0])
  end

  it "dates the recovery at the first close back at the old peak" do
    expect(episodes.first.recovery_date).to eq(Date.new(2020, 1, 8))
  end

  it "keeps a decline that has not recovered yet" do
    last = episodes.last

    expect([last.peak_date, last.recovered?, last.depth.round(1)]).to eq([Date.new(2020, 1, 8), false, -20.0])
  end

  it "keeps only declines at least as deep as the threshold" do
    expect(episodes(threshold: 30).size).to eq(1)
  end

  describe "the lowest day of each month" do
    let(:closes) do
      { Date.new(2019, 11, 29) => 100.0, Date.new(2019, 12, 2) => 90.0, Date.new(2019, 12, 9) => 130.0,
        Date.new(2019, 12, 30) => 104.0, Date.new(2020, 1, 2) => 91.0, Date.new(2020, 1, 10) => 143.0 }
    end

    it "is the one the furthest below the record of its day, not the one with the lowest close, until the fall is over" do
      expect(described_class.call(symbol: "^TEST", since: nil, from_first_close: true).lowest_months)
        .to eq([[Date.new(2019, 11, 29), 0.0], [Date.new(2019, 12, 30), -20.0], [Date.new(2020, 1, 2), -30.0],
                [Date.new(2020, 1, 10), 0.0]])
    end

    it "starts once the first close is regained, since a higher one may have come before" do
      expect(described_class.call(symbol: "^TEST", since: nil).lowest_months)
        .to eq([[Date.new(2019, 12, 30), -20.0], [Date.new(2020, 1, 2), -30.0], [Date.new(2020, 1, 10), 0.0]])
    end

    context "with two falls in one month" do
      let(:closes) do
        { Date.new(2020, 1, 2) => 100.0, Date.new(2020, 1, 3) => 50.0, Date.new(2020, 1, 6) => 100.0,
          Date.new(2020, 1, 7) => 75.0, Date.new(2020, 1, 8) => 90.0 }
      end

      it "gives the lowest day of each" do
        expect(described_class.call(symbol: "^TEST", since: nil, from_first_close: true).lowest_months)
          .to eq([[Date.new(2020, 1, 3), -50.0], [Date.new(2020, 1, 7), -25.0]])
      end
    end

    context "with a hole in the history" do
      let(:closes) do
        { Date.new(2018, 12, 3) => 400.0, Date.new(2018, 12, 4) => 300.0, Date.new(2018, 12, 5) => 400.0, Date.new(2018, 12, 6) => 200.0,
          Date.new(2019, 12, 2) => 100.0, Date.new(2019, 12, 3) => 120.0, Date.new(2019, 12, 4) => 90.0 }
      end

      it "counts from the records of the same side, without the fall whose end is unknown", :aggregate_failures do
        result = described_class.call(symbol: "^TEST", since: nil, from_first_close: true)

        expect(result.lowest_months).to eq([[Date.new(2018, 12, 4), -25.0], [Date.new(2018, 12, 5), 0.0], [Date.new(2019, 12, 4), -25.0]])
        expect(result.episodes.map(&:trough_date)).to eq([Date.new(2018, 12, 4), Date.new(2019, 12, 4)])
      end
    end
  end

  context "with a first day during a fall, before a rebound short of the record" do
    let(:closes) do
      { Date.new(2019, 11, 29) => 90.0, Date.new(2019, 12, 2) => 100.0, Date.new(2019, 12, 9) => 80.0, Date.new(2019, 12, 30) => 95.0,
        Date.new(2020, 1, 2) => 70.0, Date.new(2020, 1, 8) => 110.0, Date.new(2020, 1, 10) => 88.0 }
    end

    it "lists and draws from the next record close", :aggregate_failures do
      result = described_class.call(symbol: "^TEST", since: "2019-12-09", threshold: 10)

      expect(result.episodes.map(&:peak_date)).to eq([Date.new(2020, 1, 8)])
      expect(result.lowest_months).to eq([[Date.new(2020, 1, 10), -20.0]])
    end
  end

  context "with a first day during a fall too small for the list" do
    let(:closes) do
      { Date.new(2019, 11, 29) => 90.0, Date.new(2019, 12, 2) => 100.0, Date.new(2019, 12, 9) => 95.0,
        Date.new(2019, 12, 30) => 110.0, Date.new(2020, 1, 8) => 77.0 }
    end

    it "draws it from that day, below the record that came before" do
      expect(described_class.call(symbol: "^TEST", since: "2019-12-09", threshold: 10).lowest_months)
        .to eq([[Date.new(2019, 12, 9), -5.0], [Date.new(2020, 1, 8), -30.0]])
    end
  end

  context "with a fall that starts at the first close" do
    let(:closes) { { Date.new(2020, 1, 2) => 100.0, Date.new(2020, 1, 3) => 60.0, Date.new(2020, 1, 6) => 100.0, Date.new(2020, 1, 7) => 88.0 } }

    def peaks(**) = described_class.call(symbol: "^TEST", since: nil, threshold: 10, **).episodes.map { |episode| episode.peak_date.day }

    it "leaves it out, since a higher close may have come before" do
      expect(peaks).to eq([6])
    end

    it "keeps it on request" do
      expect(peaks(from_first_close: true)).to eq([2, 6])
    end

    it "keeps apart what it cached for the two", :aggregate_failures do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      index.update!(last_synced_at: Time.current)

      expect(peaks).to eq([6])
      expect(peaks(from_first_close: true)).to eq([2, 6])
    end
  end

  context "with a first close that is never regained" do
    let(:closes) { { Date.new(2020, 1, 2) => 100.0, Date.new(2020, 1, 3) => 60.0, Date.new(2020, 1, 6) => 90.0 } }

    it "knows no record to count from" do
      expect(described_class.call(symbol: "^TEST", since: nil)).to be_nil
    end
  end

  context "with a cached result" do
    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      index.update!(last_synced_at: Time.current)
      episodes
    end

    it "keeps apart the declines of another threshold or first day", :aggregate_failures do
      later = described_class.call(symbol: "^TEST", since: "2020-01-07", threshold: 10).episodes

      expect(episodes(threshold: 30).map(&:peak_date)).to eq([Date.new(2020, 1, 3)])
      expect(later.map(&:peak_date)).to eq([Date.new(2020, 1, 8)])
    end
  end

  context "with a hole in the history" do
    let(:closes) do
      { Date.new(2019, 1, 2) => 100.0, Date.new(2019, 1, 3) => 120.0, Date.new(2019, 1, 4) => 80.0,
        Date.new(2019, 6, 3) => 50.0, Date.new(2019, 6, 4) => 40.0, Date.new(2019, 6, 5) => 60.0 }
    end

    it "never measures a decline across the hole or from the first bar after it", :aggregate_failures do
      expect(described_class.call(symbol: "^TEST", since: "2019-01-01", threshold: 10)).to be_nil
      expect(described_class.call(symbol: "^TEST", since: nil, threshold: 10, from_first_close: true)).to be_nil
    end
  end

  context "without a decline as deep as the threshold" do
    it "returns nil so no empty table renders" do
      expect(described_class.call(symbol: "^TEST", since: "2020-01-01", threshold: 60)).to be_nil
    end
  end
end
