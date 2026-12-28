# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The amounts beside a strategy's chart", :js do
  before { driven_by(:selenium_chrome_headless) }

  # Each amount with its height in the chart, from the lowest up.
  def amounts_beside(*values)
    days = values.each_index.map { |i| (Date.new(2025, 3, 3) + i.weeks).iso8601 }
    visit arena_backtest_path(create(:arena_backtest, :own_rules, equity: days.zip(values), final_value: values.last))
    read_price_chart("chart.scales.y.ticks.map(({ label, value }) => [label, chart.scales.y.getPixelForValue(value)])")
  end

  def closest(amounts) = amounts.map(&:last).each_cons(2).map { |lower, higher| lower - higher }.min

  it "are round, and never one over another", :aggregate_failures do
    ten_fold = amounts_beside(100_000, 60_000, 1_050_000)
    expect(ten_fold.map(&:first)).to eq(%w[$60,000 $100,000 $200,000 $300,000 $500,000 $1,000,000 $1,500,000])
    expect(closest(ten_fold)).to be >= 28

    six_fold = amounts_beside(100_000, 640_000)
    expect(six_fold.map(&:first)).to include("$100,000", "$150,000", "$200,000", "$300,000", "$500,000")
    expect(closest(six_fold)).to be >= 28
  end

  it "are several for a strategy that hardly moved" do
    expect(amounts_beside(100_000, 95_000, 110_000).map(&:first)).to include("$95,000", "$100,000", "$105,000", "$110,000")
  end
end
