# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::YieldLevelsService do
  # One close a month, from the first of January 2001.
  def seed(symbol, *values)
    dates = values.each_index.map { |i| Date.new(2001, 1, 1) >> i }
    seed_asset_values(create(:index, symbol: symbol), dates) { |_date, i| { open: values[i], close: values[i] } }
  end

  def row(result, from) = result.rows.find { |row| row.from == from }

  context "with both histories" do
    subject(:result) { described_class.call }

    before do
      seed("^TNX", 1.99, 2, 2.5, 2.9, *([4.5] * 11), 5)
      seed("^GSPC", 100, 100, 100, 100, *([100] * 8), 130, 90, 110, 140)
    end

    it "sorts each day by the level of its yield, a level taking its lower limit", :aggregate_failures do
      expect(result.rows.map { |row| [row.from, row.to] }).to eq([[nil, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 8], [8, nil]])
      expect(result.rows.map { |row| row.share_of_days * 16 / 100 }).to eq([1, 3, 0, 11, 1, 0, 0])
    end

    it "measures the index one year after each day, once that year is known", :aggregate_failures do
      expect(row(result, nil)).to have_attributes(rise_share: 100, median: be_within(0.001).of(30))
      expect(row(result, 2)).to have_attributes(rise_share: be_within(0.01).of(66.67), median: be_within(0.001).of(10))
      expect(row(result, 4)).to have_attributes(rise_share: nil, median: nil)
      expect(result.overall).to match(rise_share: 75, median: be_within(0.001).of(20))
    end

    it "gives the latest close and its level" do
      expect(result).to have_attributes(first_date: Date.new(2001, 1, 1), as_of: Date.new(2002, 4, 1), level: 5, current: 4)
    end
  end

  it "leaves out the days without a close of the index", :aggregate_failures do
    seed("^TNX", *([4] * 14))
    seed("^GSPC", *([100] * 14))
    Asset.find_by_symbol("^GSPC").asset_values.find_by(date: Date.new(2001, 1, 1)).destroy!

    expect(described_class.call).to have_attributes(first_date: Date.new(2001, 2, 1), overall: { rise_share: 0, median: 0 })
  end

  it "has no result until a full year is known, or without one of the two", :aggregate_failures do
    seed("^TNX", *([4] * 12))
    expect(described_class.call).to be_nil
    seed("^GSPC", *([100] * 12))
    expect(described_class.call).to be_nil
  end
end
