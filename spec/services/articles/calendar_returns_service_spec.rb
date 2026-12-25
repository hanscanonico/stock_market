# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::CalendarReturnsService do
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^TEST", name: "Test Index") }
  let(:closes) do
    {
      Date.new(2021, 12, 31) => 100.0,
      Date.new(2022, 12, 30) => 80.0,
      Date.new(2023, 12, 29) => 100.0,
      Date.new(2024, 12, 31) => 125.0,
      Date.new(2025, 6, 30) => 150.0
    }
  end

  before { seed_asset_values(index, closes.keys) { |date| { close: closes.fetch(date) } } }

  it "measures each year from the previous year-end close" do
    rows = described_class.call(symbol: "^TEST").rows

    expect(rows.map(&:year)).to eq([2022, 2023, 2024, 2025])
    expect(rows.map { |row| row.change.round(1) }).to eq([-20.0, 25.0, 25.0, 20.0])
  end

  it "marks the unfinished latest year as year-to-date" do
    expect(described_class.call(symbol: "^TEST").rows.map(&:ytd)).to eq([false, false, false, true])
  end

  it "summarizes only full years" do
    result = described_class.call(symbol: "^TEST")

    expect(result.positive_count).to eq(2)
    expect(result.best.year).to eq(2023)
    expect(result.worst.year).to eq(2022)
  end

  it "starts at the requested year" do
    expect(described_class.call(symbol: "^TEST", from_year: 2024).rows.map(&:year)).to eq([2024, 2025])
  end

  context "with the latest close in the last week of a year still under way" do
    before do
      travel_to(Date.new(2025, 12, 29))
      seed_asset_values(index, [Date.new(2025, 12, 26)]) { { close: 90.0 } }
    end

    it "keeps that year out of the full-year summary" do
      result = described_class.call(symbol: "^TEST")

      expect(result.rows.last.ytd).to be(true)
      expect(result.worst.year).to eq(2022)
    end
  end

  context "with a year that has just ended" do
    { "2026-12-30" => ["2027-01-01", true], "2026-12-31" => ["2027-01-01", false],
      "2022-12-29" => ["2023-01-01", true], "2022-12-30" => ["2023-01-01", false] }.each do |last_close, (today, running)|
      context "with a last close on #{last_close}" do
        let(:closes) { { Date.new(Date.parse(last_close).year - 1, 12, 31) => 100.0, Date.parse(last_close) => 110.0 } }

        it "#{running ? 'waits for the close of' : 'is full at the close of'} its last weekday" do
          travel_to(Date.parse(today))

          expect(described_class.call(symbol: "^TEST").rows.sole.ytd).to be(running)
        end
      end
    end
  end

  context "with a last session that the price source lacks" do
    let(:closes) { { Date.new(2021, 12, 31) => 100.0, Date.new(2022, 12, 30) => 80.0, Date.new(2023, 12, 29) => 100.0 } }

    before { stub_const("OfficialYearEnds::CLOSES", "^TEST" => { Date.new(2022, 12, 31) => 125.0, Date.new(2019, 12, 31) => 50.0 }) }

    it "measures that year and the next from the official close" do
      rows = described_class.call(symbol: "^TEST").rows

      expect(rows.map { |row| [row.year, row.change.round(1)] }).to eq([[2022, 25.0], [2023, -20.0]])
    end
  end

  context "with a cached result" do
    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      index.update!(last_synced_at: Time.current, current_price_date: closes.keys.last)
    end

    it "keeps apart the tables that start in different years" do
      described_class.call(symbol: "^TEST")

      expect(described_class.call(symbol: "^TEST", from_year: 2024).rows.map(&:year)).to eq([2024, 2025])
    end

    it "keeps apart the currencies" do
      euro = create(:foreign_exchange, symbol: "EURUSD=X", currency: "USD")
      seed_asset_values(euro, closes.keys) { |_date, i| { close: i.even? ? 1.0 : 2.0 } }
      euro.refresh_price_cache!
      euro.update!(last_synced_at: Time.current)

      changes = [nil, "EUR"].map { |currency| described_class.call(symbol: "^TEST", currency: currency).rows.map(&:change) }
      expect(changes.first).not_to eq(changes.last)
    end

    it "takes a corrected official close into account at once" do
      described_class.call(symbol: "^TEST")
      stub_const("OfficialYearEnds::CLOSES", "^TEST" => { Date.new(2024, 12, 31) => 200.0 })

      expect(described_class.call(symbol: "^TEST").rows.find { |row| row.year == 2024 }.change).to be_within(0.01).of(100)
    end
  end

  context "with years missing from the history" do
    let(:closes) do
      { Date.new(1959, 12, 31) => 60.0, Date.new(1960, 4, 21) => 55.0, Date.new(1970, 12, 31) => 92.0,
        Date.new(1971, 12, 31) => 102.0 }
    end

    it "drops every year it cannot measure from a December close to a December close" do
      expect(described_class.call(symbol: "^TEST").rows.map(&:year)).to eq([1971])
    end
  end
end
