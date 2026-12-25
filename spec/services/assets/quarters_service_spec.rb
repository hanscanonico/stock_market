# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::QuartersService do
  subject(:result) { described_class.call(symbol: "^GSPC") }

  let(:index) { create(:index, symbol: "^GSPC") }

  def seed(closes)
    seed_asset_values(index, closes.keys.map { |day| Date.parse(day) }) { |_date, i| { close: closes.values[i] } }
  end

  def quarters = result.quarters.map { |quarter| [quarter.year, quarter.number, quarter.change, quarter.complete] }

  context "with closes from September 2023 to February 2025" do
    before do
      seed("2023-09-29" => 100, "2023-10-16" => 95, "2023-10-31" => 90, "2023-11-30" => 95, "2023-12-29" => 110,
           "2024-01-15" => 105, "2024-01-31" => 100, "2024-02-29" => 100, "2024-03-28" => 121,
           "2024-04-15" => 119, "2024-04-30" => 120, "2024-05-31" => 130, "2024-06-28" => 121,
           "2024-07-15" => 118, "2024-07-31" => 120, "2024-08-30" => 125, "2024-09-30" => 108.9,
           "2024-10-31" => 110, "2024-11-29" => 120, "2024-12-16" => 125, "2024-12-31" => 132,
           "2025-01-31" => 140, "2025-02-14" => 145.2)
    end

    it "measures each quarter from the last close of the one before, the current one to its last close" do
      expect(quarters).to eq([[2023, 4, 10, true], [2024, 1, 10, true], [2024, 2, 0, true], [2024, 3, -10, true],
                              [2024, 4, 21.212121212, true], [2025, 1, 10, false]])
    end

    it "measures each year the same way, without the one that lacks a start", :aggregate_failures do
      expect(result.years).to eq(2023 => nil, 2024 => 20, 2025 => 10)
      expect(result.last_date).to eq(Date.new(2025, 2, 14))
    end
  end

  it "completes a quarter with its last session" do
    seed("2023-12-29" => 100, "2024-01-15" => 100, "2024-02-15" => 100, "2024-03-15" => 105, "2024-03-29" => 110)

    expect(quarters).to eq([[2024, 1, 10, true]])
  end

  it "leaves out a quarter whose last days are missing, and the one after it" do
    seed("2023-12-29" => 100, "2024-01-31" => 100, "2024-02-29" => 100, "2024-03-20" => 100, "2024-04-10" => 100, "2024-05-10" => 100,
         "2024-06-10" => 100, "2024-06-28" => 100, "2024-07-26" => 105)

    expect(quarters).to eq([[2024, 3, 5, false]])
  end

  it "starts again after a hole in the history" do
    seed("2023-12-29" => 100, "2024-01-31" => 100, "2024-02-29" => 100, "2024-03-29" => 110,
         "2024-06-28" => 110, "2024-07-26" => 110, "2024-08-23" => 110, "2024-09-20" => 110, "2024-09-30" => 110, "2024-10-15" => 121)

    expect(quarters).to eq([[2024, 3, 0, true], [2024, 4, 10, false]])
  end

  it "has no result without two ends of quarters, or without the asset", :aggregate_failures do
    expect(described_class.call(symbol: "^FCHI")).to be_nil
    seed("2024-01-31" => 100, "2024-02-15" => 110)
    expect(result).to be_nil
  end
end
