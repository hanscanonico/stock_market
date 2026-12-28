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

  {
    "went up tenfold" => [[100_000, 60_000, 1_050_000], %w[$100,000 $200,000 $300,000 $500,000 $1,000,000]],
    "went up sixfold" => [[100_000, 640_000], %w[$100,000 $150,000 $200,000 $300,000 $500,000]],
    "hardly moved" => [[100_000, 110_000, 126_000], %w[$100,000 $110,000 $120,000 $130,000]]
  }.each do |what_it_did, (values, round_ones)|
    it "are round and never one over another for one that #{what_it_did}", :aggregate_failures do
      amounts = amounts_beside(*values)

      expect(amounts.map(&:first)).to include(*round_ones)
      expect(amounts.map(&:last).each_cons(2).map { |lower, higher| lower - higher }).to all(be >= 28)
    end
  end
end
