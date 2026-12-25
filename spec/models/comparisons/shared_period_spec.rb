# frozen_string_literal: true

require "rails_helper"

RSpec.describe Comparisons::SharedPeriod do
  let(:bar) { Struct.new(:date, :close) }
  let(:ten_years) { bars("2022-01-03" => 1.63, "2022-01-04" => 1.6, "2026-12-22" => 5.0, "2026-12-23" => 5.2) }
  let(:three_months) { bars("2021-12-31" => 0.04, "2022-01-04" => 0.08, "2026-12-22" => 5.32) }

  def bars(closes) = closes.map { |date, close| bar.new(Date.parse(date), BigDecimal(close.to_s)) }

  it "reads both closes on the first and the last day they share", :aggregate_failures do
    period = described_class.between(ten_years, three_months)

    expect(period.first).to have_attributes(date: Date.new(2022, 1, 4), closes: [1.6, 0.08])
    expect(period.last).to have_attributes(date: Date.new(2026, 12, 22), closes: [5.0, 5.32])
  end

  it "takes the second close from the first, so that an inverted curve is negative", :aggregate_failures do
    period = described_class.between(ten_years, three_months)

    expect(period.first.gap).to eq(1.52)
    expect(period.last.gap).to eq(-0.32)
  end

  it "counts the gap between the closes as they are written: 4.14% and 3.55%" do
    period = described_class.between(bars("2026-12-22" => 4.135, "2026-12-23" => 5), bars("2026-12-22" => 3.554, "2026-12-23" => 4))

    expect(period.first.gap).to eq(0.59)
  end

  it "gives the change of each, in percent" do
    expect(described_class.between(ten_years, three_months).changes).to eq([212.5, 6550])
  end

  it "reads the closes in any order" do
    period = described_class.between(ten_years.reverse, three_months.shuffle)

    expect([period.first.date, period.last.date]).to eq([Date.new(2022, 1, 4), Date.new(2026, 12, 22)])
  end

  it "is nil without two days in common", :aggregate_failures do
    one_day = bars("2022-01-04" => 1.6)
    other_days = bars("2022-01-05" => 1.6, "2026-12-24" => 5.0)

    [one_day, other_days, []].each { |closes| expect(described_class.between(closes, three_months)).to be_nil }
  end
end
