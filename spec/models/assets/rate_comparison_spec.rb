# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::RateComparison do
  subject(:rates) { described_class.new(main_values: ten_years, comparison_values: three_months) }

  let(:bar) { Struct.new(:date, :close) }
  let(:ten_years) { bars("2022-01-03" => 1.63, "2022-01-04" => 1.67, "2026-12-22" => 5.01, "2026-12-23" => 5.2) }
  let(:three_months) { bars("2021-12-31" => 0.04, "2022-01-04" => 0.08, "2026-12-22" => 5.33) }

  def bars(closes) = closes.map { |date, close| bar.new(Date.parse(date), BigDecimal(close.to_s)) }

  it "reads both rates on the first and the last day they share", :aggregate_failures do
    expect(rates.first).to have_attributes(date: Date.new(2022, 1, 4), main: 1.67, comparison: 0.08)
    expect(rates.last).to have_attributes(date: Date.new(2026, 12, 22), main: 5.01, comparison: 5.33)
  end

  it "takes the second rate from the first, so that an inverted curve is negative", :aggregate_failures do
    expect(rates.first.gap).to eq(1.59)
    expect(rates.last.gap).to eq(-0.32)
  end

  it "gives each rate's change in points", :aggregate_failures do
    expect(rates.main_change).to eq(3.34)
    expect(rates.comparison_change).to eq(5.25)
  end
end
