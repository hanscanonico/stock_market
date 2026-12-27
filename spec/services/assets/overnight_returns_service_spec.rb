# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::OvernightReturnsService do
  # { "2026-01-05" => [open, close] }
  def seed(bars, symbol = "SPY", range: 0.5)
    bars = bars.transform_keys { |date| Date.iso8601(date) }
    seed_asset_values(create(:stock, symbol: symbol), bars.keys) do |date, _i|
      { open: bars[date].first, close: bars[date].last, high: bars[date].max + range, low: bars[date].min - range }
    end
  end

  def call(symbol: "SPY", from: nil) = described_class.call(symbol: symbol, from: from)
  def parts(growth) = [growth.night, growth.session, growth.whole].map { |part| part.round(4) }

  it "splits each day at the open, and gives a night to the year it ends in", :aggregate_failures do
    seed({ "2025-12-30" => [90, 100], "2025-12-31" => [110, 99], "2026-01-02" => [108.9, 130.68], "2026-01-05" => [130.68, 117.612] })

    expect(call.years.transform_values { |growth| parts(growth) }).to eq(2025 => [1.1, 0.9, 0.99], 2026 => [1.1, 1.08, 1.188])
    expect(parts(call.total)).to eq([1.21, 0.972, 1.1761])
    expect(call).to have_attributes(first_date: Date.new(2025, 12, 30), last_date: Date.new(2026, 1, 5), days: 3)
  end

  it "says what 1 had become by the last session of each month, from the first close on" do
    seed({ "2025-12-30" => [90, 100], "2025-12-31" => [110, 99], "2026-01-02" => [108.9, 130.68], "2026-01-05" => [130.68, 117.612] })

    expect(call.months.map { |date, grown| [date.iso8601, parts(grown)] })
      .to eq([["2025-12-30", [1, 1, 1]], ["2025-12-31", [1.1, 0.9, 0.99]], ["2026-01-05", [1.21, 0.972, 1.1761]]])
  end

  it "counts the nights and the sessions that rose, not those that stayed flat", :aggregate_failures do
    seed({ "2026-01-05" => [100, 100], "2026-01-06" => [101, 101], "2026-01-07" => [101, 102], "2026-01-08" => [103, 102],
           "2026-01-09" => [101, 101] })

    expect(call.rising_nights).to eq(50)
    expect(call.rising_sessions).to eq(25)
  end

  it "counts a year end without an open as a session" do
    seed({ "2015-12-29" => [4600, 4700], "2015-12-30" => [4700, 4677.14], "2016-01-04" => [4600, 4522.45] }, "^FCHI")

    expect(parts(call(symbol: "^FCHI").years.fetch(2015))).to eq([1, (4637.06 / 4700).round(4), (4637.06 / 4700).round(4)])
  end

  it "counts a day that came with only its close as a session" do
    seed({ "2026-01-05" => [100, 100], "2026-01-06" => [110, 110] }, range: 0)

    expect(parts(call.total)).to eq([1, 1.1, 1.1])
  end

  it "starts where it is told to, and after the last hole in the history", :aggregate_failures do
    seed({ "2025-10-01" => [1, 1], "2026-01-05" => [100, 100], "2026-01-06" => [110, 110], "2026-01-07" => [110, 121] })

    expect(parts(call.total)).to eq([1.1, 1.1, 1.21])
    expect(parts(call(from: Date.new(2026, 1, 6)).total)).to eq([1, 1.1, 1.1])
  end

  it "has no answer without two closes", :aggregate_failures do
    expect(call).to be_nil
    seed({ "2026-01-05" => [100, 100] })

    expect(call).to be_nil
  end
end
