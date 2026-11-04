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
    around { |example| travel_to(Date.new(2025, 12, 29)) { example.run } }

    before { seed_asset_values(index, [Date.new(2025, 12, 26)]) { { close: 90.0 } } }

    it "keeps that year out of the full-year summary" do
      result = described_class.call(symbol: "^TEST")

      expect(result.rows.last.ytd).to be(true)
      expect(result.worst.year).to eq(2022)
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
