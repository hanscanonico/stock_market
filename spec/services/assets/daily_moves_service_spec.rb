# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::DailyMovesService do
  def seed(closes)
    closes = closes.transform_keys { |date| Date.iso8601(date) }
    seed_asset_values(create(:index, symbol: "^GSPC"), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def call(from: nil) = described_class.call(symbol: "^GSPC", from: from)
  def pairs(counts) = counts.transform_values { |count| [count.rises, count.falls] }

  it "counts a day in every size it reaches, exact ones included", :aggregate_failures do
    seed("2026-01-05" => 100, "2026-01-06" => 101, "2026-01-07" => 101.5, "2026-01-08" => 104.545,
         "2026-01-09" => 102.4541, "2026-01-12" => 97, "2026-01-13" => 101.85)

    # Up 1%, 0.5% and 3%, down 2% and 5.3%, up 5%.
    expect(pairs(call.sizes)).to eq(1 => [3, 2], 2 => [2, 2], 3 => [2, 1], 4 => [1, 1], 5 => [1, 1])
    expect(call.sizes.fetch(1).total).to eq(5)
    expect(call).to have_attributes(sessions: 6, first_date: Date.new(2026, 1, 5), last_date: Date.new(2026, 1, 13))
  end

  it "counts an exact 1% that floats put just below" do
    seed("2026-01-05" => 0.07, "2026-01-06" => 0.0707)

    expect(pairs(call.sizes).fetch(1)).to eq([1, 0])
  end

  it "leaves out a 0.999% day" do
    seed("2026-01-05" => 1000, "2026-01-06" => 1009.99)

    expect(pairs(call.sizes).fetch(1)).to eq([0, 0])
  end

  it "gives each move to the year of its close, with a zero for a calm year", :aggregate_failures do
    seed("2024-12-30" => 100, "2024-12-31" => 98, "2025-01-02" => 95, "2025-01-03" => 97, "2025-01-31" => 97.1,
         "2025-02-28" => 97.2, "2025-03-28" => 97.3, "2025-04-28" => 97.2, "2025-05-28" => 97.3, "2025-06-27" => 97.2,
         "2025-07-28" => 97.3, "2025-08-28" => 97.2, "2025-09-26" => 97.3, "2025-10-27" => 97.2, "2025-11-26" => 97.3,
         "2025-12-26" => 97.2, "2026-01-02" => 97.3)

    expect(call.years.transform_values { |sizes| pairs(sizes) }).to eq(
      2024 => { 1 => [0, 1], 2 => [0, 1], 3 => [0, 0] },
      2025 => { 1 => [1, 1], 2 => [1, 1], 3 => [0, 1] },
      2026 => { 1 => [0, 0], 2 => [0, 0], 3 => [0, 0] }
    )
  end

  it "starts where it is told to, and after the last hole in the history", :aggregate_failures do
    seed("2025-10-01" => 1, "2025-10-02" => 2, "2026-01-05" => 100, "2026-01-06" => 110, "2026-01-07" => 120)

    expect(call).to have_attributes(sessions: 2, first_date: Date.new(2026, 1, 5))
    expect(call(from: Date.new(2026, 1, 6))).to have_attributes(sessions: 1, first_date: Date.new(2026, 1, 6))
  end

  it "has no answer without two closes", :aggregate_failures do
    expect(call).to be_nil
    seed("2026-01-05" => 100)

    expect(call).to be_nil
  end
end
