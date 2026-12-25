# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::HalfYearsService do
  subject(:result) { described_class.call(symbol: "^GSPC") }

  let(:index) { create(:index, symbol: "^GSPC") }

  def seed(closes)
    seed_asset_values(index, closes.keys.map { |day| Date.parse(day) }) { |_date, i| { close: closes.values[i] } }
  end

  def monthly(from, to)
    months = (Date.parse(from)..Date.parse(to)).map(&:end_of_month).uniq
    seed(months.to_h { |date| [date.to_s, yield(date)] })
  end

  def halves = result.halves.map { |half| [half.last_month.strftime("%Y-%m"), half.change, half.complete] }

  it "measures each half from the last close of the one before, the current one to its last close", :aggregate_failures do
    levels = { "2023-04" => 100, "2023-10" => 90, "2024-04" => 108, "2024-10" => 108, "2024-11" => 135 }
    monthly("2023-03-01", "2024-11-30") { |date| levels.fetch(date.strftime("%Y-%m"), 500) }

    expect(halves).to eq([["2023-10", -10, true], ["2024-04", 20, true], ["2024-10", 0, true], ["2025-04", 25, false]])
    expect(result.halves.first.to_h).to include(before: 100, close: 90)
    expect(result.last_date).to eq(Date.new(2024, 11, 30))
  end

  it "completes a half with its last session", :aggregate_failures do
    monthly("2023-10-01", "2024-04-30") { |date| date.month == 4 ? 110 : 100 }
    expect(halves).to eq([["2024-04", 10, true]])

    index.asset_values.find_by(date: "2024-04-30").update!(date: "2024-04-29")
    expect(described_class.call(symbol: "^GSPC").halves.sole).to have_attributes(change: 10, complete: false)
  end

  it "leaves out a half whose last days are missing, and the one after it" do
    monthly("2023-04-01", "2024-10-31") { |date| date.year == 2024 && date.month == 10 ? 121 : 110 }
    index.asset_values.find_by(date: "2023-10-31").update!(date: "2023-10-20")

    expect(halves).to eq([["2024-10", 10, true]])
  end

  it "starts again after a hole in the history" do
    monthly("2023-04-01", "2024-11-30") { |date| date.year == 2023 ? 100 : 110 }
    index.asset_values.where(date: Date.new(2023, 6)..Date.new(2023, 8, 31)).delete_all

    expect(halves).to eq([["2024-04", 10, true], ["2024-10", 0, true], ["2025-04", 0, false]])
  end

  it "has nothing to show without a complete start, without prices or without the index", :aggregate_failures do
    expect(result).to be_nil
    index
    expect(described_class.call(symbol: "^GSPC")).to be_nil
    seed("2024-05-15" => 100, "2024-06-14" => 110)
    expect(described_class.call(symbol: "^GSPC")).to be_nil
  end
end
