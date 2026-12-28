# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SideBySide do
  def tested(name, equity, **) = build(:arena_backtest, :own_rules, name: name, equity: equity, **)

  let(:older) do
    tested("Older", [["2024-01-01", 100_000.0], ["2024-07-01", 200_000.0], ["2024-12-31", 300_000.0], ["2025-03-31", 150_000.0]],
           benchmark_symbol: "SPY",
           benchmark: [["2024-01-01", 100_000.0], ["2024-07-01", 110_000.0], ["2024-12-31", 121_000.0], ["2025-03-31", 132_000.0]])
  end
  let(:newer) { tested("Newer", [["2024-07-01", 99_950.0], ["2024-09-30", 80_000.0], ["2024-12-31", 110_000.0], ["2025-06-30", 130_000.0]]) }
  let(:together) { described_class.new([older, newer]) }

  def figures(row) = [row.backtest&.name, row.final_value.round, row.max_drawdown]

  it "counts each from one stake on the first day they share to the last one, the asset held among them", :aggregate_failures do
    expect(together).to have_attributes(starts_on: Date.new(2024, 7, 1), ends_on: Date.new(2025, 3, 31), shared?: true)
    expect(together.rows.map { |row| figures(row) }).to eq([[nil, 120_000, 0.0], ["Newer", 110_000, -19.96], ["Older", 75_000, -50.0]])
  end

  it "says how much each made a year once they share one", :aggregate_failures do
    expect(together.rows.map(&:annual_return_pct)).to eq([nil, nil, nil])

    newer.equity = [["2024-01-01", 100_000.0], ["2025-01-01", 121_000.0], ["2025-03-31", 121_000.0]]
    expect(described_class.new([older, newer]).tested.map(&:annual_return_pct)).to eq([38.47, 16.53])
  end

  it "has nothing to compare with one that began on its last day" do
    expect(described_class.new([older, tested("Later", [["2025-03-31", 100_000.0], ["2025-04-30", 90_000.0]])])).not_to be_shared
  end

  it "holds what most of the tests are compared with, or the S&P 500 if it is a draw", :aggregate_failures do
    apple = tested("Apple", older.equity, benchmark_symbol: "AAPL", benchmark: [["2024-01-01", 100_000.0], ["2025-03-31", 90_000.0]])

    expect(described_class.new([apple, older]).held_symbol).to eq("SPY")
    expect(described_class.new([apple, older, apple]).held_label).to eq("AAPL buy and hold (no fees)")
    expect(described_class.new([newer, newer])).to have_attributes(held: nil, held_symbol: nil)

    bitcoin = tested("Bitcoin", older.equity, benchmark_symbol: "BTC-USD", benchmark: apple.benchmark)
    expect([[apple, bitcoin], [bitcoin, apple]].map { |tests| described_class.new(tests).held_symbol }.uniq).to be_one
  end

  it "draws a value for every day, the one before on a day without a price", :aggregate_failures do
    chart = together.chart_data

    expect(chart[:labels]).to eq(%w[2024-07-01 2024-09-30 2024-12-31 2025-03-31])
    expect(chart[:datasets].pluck(:label, :data))
      .to eq([["Older", [100_000.0, 100_000.0, 150_000.0, 75_000.0]], ["Newer", [99_950.0, 80_000.0, 110_000.0, 110_000.0]],
              ["SPY buy and hold (no fees)", [100_000.0, 100_000.0, 110_000.0, 120_000.0]]])
    expect(chart[:datasets].pluck(:borderColor).uniq.size).to eq(3)
  end

  it "draws fewer days than a screen has room for, the last one always" do
    stub_const("Arena::SideBySide::MOST_POINTS", 3)

    expect(together.chart_data).to include(labels: %w[2024-07-01 2024-12-31 2025-03-31])
  end
end
