# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlerts::PastYearService do
  let(:asset) { create(:crypto) }
  let(:last_day) { Date.new(2026, 12, 22) }

  # One close a day up to December 22.
  def seed(*closes)
    seed_asset_values(asset, (0...closes.size).map { |ago| last_day - ago }.reverse) { |_date, i| { close: closes[i] } }
  end

  def past_year(comparator, **right)
    right = { threshold: 100 } if right.empty?
    condition = ScreenerCriteria.new(indicator_kind: "sma", period: 2, output: "value", comparator: comparator, **right)
    described_class.call(condition: condition, asset: asset)
  end

  # An average of two days at 90, then at 110 on each day of +highs+, counted back from the last one.
  def flat_year(*highs, days: 500)
    seed(*Array.new(days) { |i| highs.include?(days - 1 - i) ? 130 : 90 })
  end

  it "counts the crossings of the past year alone", :aggregate_failures do
    flat_year(400, 200, 10)

    expect(past_year("crosses_above")).to have_attributes(dates: [last_day - 200, last_day - 10], since: nil, holds: false)
    expect(past_year("crosses_below").dates).to eq([last_day - 198, last_day - 8])
  end

  it "counts the days on which a level began to hold, and says if it does now", :aggregate_failures do
    flat_year(10, 9, 8, 0)

    expect(past_year("is_above")).to have_attributes(dates: [last_day - 10, last_day], holds: true)
    expect(past_year("is_below")).to have_attributes(dates: [last_day - 6], holds: false)
  end

  it "compares two series" do
    flat_year(10)
    expect(past_year("crosses_below", compare_kind: "price", compare_output: "value").dates).to eq([last_day - 10])
  end

  it "gives the first day counted of a short history" do
    flat_year(5, days: 30)
    expect(past_year("crosses_above")).to have_attributes(dates: [last_day - 5], since: last_day - 27)
  end

  it "has no answer without two values in a row", :aggregate_failures do
    expect(past_year("crosses_above")).to be_nil
    seed(90, 110)
    expect(past_year("crosses_above")).to be_nil
  end
end
