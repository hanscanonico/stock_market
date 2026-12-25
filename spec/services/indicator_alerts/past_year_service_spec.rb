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

  def spec_of(kind, period, output) = Indicators::IndicatorSpec.new(kind: kind, period: period, params: {}, output: output)

  # An average of two days at 90, then at 110 on each day of +highs+, counted back from the last one.
  def flat_year(*highs, days: 500)
    seed(*Array.new(days) { |i| highs.include?(days - 1 - i) ? 130 : 90 })
  end

  it "counts the crossings of the past year alone", :aggregate_failures do
    flat_year(400, 200, 10)

    expect(past_year("crosses_above")).to have_attributes(dates: [last_day - 200, last_day - 10], days: 365, since: nil)
    expect(past_year("crosses_below").dates).to eq([last_day - 198, last_day - 8])
  end

  it "counts all the days of a level, those of a year that began with it too", :aggregate_failures do
    flat_year(10, 9, 8, 0)
    expect(past_year("is_above").dates).to eq([10, 9, 8, 7, 0].map { last_day - it })
    expect(past_year("is_below")).to have_attributes(dates: have_attributes(size: 360, first: last_day - 364), days: 365)
  end

  # The size of its window changes the value of an indicator that adds volumes up, or that is smoothed for long.
  { "obv" => nil, "klinger" => nil, "rsi" => 14 }.each do |kind, period|
    it "finds the days on which an alert on the #{kind} would have gone off", :aggregate_failures do
      noise = Random.new(1)
      prices = Array.new(1300) { noise.rand(80..120) }
      seed_asset_values(asset, (0...1300).map { last_day - it }.reverse) { |_date, i| { close: prices[i], volume: noise.rand(1000..9000) } }
      output = IndicatorConfig::REGISTRY.fetch(kind.to_sym).alert_outputs.keys.first
      threshold = Indicators::DailyReadingsService.call(asset: asset, spec: spec_of(kind, period, output)).values.map(&:last).sort[180]
      condition = ScreenerCriteria.new(indicator_kind: kind, period: period, output: output, comparator: "crosses_above", threshold: threshold)
      fired = (0..364).map { last_day - it }.select do |day|
        Indicators::ConditionEvaluationService.answers([[condition, asset]], as_of: day).values.sole.holds?
      end

      expect(described_class.call(condition: condition, asset: asset).dates).to eq(fired.reverse)
      expect(fired.size).to be > 5
    end
  end

  it "compares two series" do
    flat_year(10)
    expect(past_year("crosses_below", compare_kind: "price", compare_output: "value").dates).to eq([last_day - 10])
  end

  it "gives the first day counted of a short history" do
    flat_year(5, days: 30)
    expect(past_year("crosses_above")).to have_attributes(dates: [last_day - 5], days: 28, since: last_day - 27)
  end

  it "has no answer without two closes in a row", :aggregate_failures do
    expect(past_year("crosses_above")).to be_nil
    seed(90, 110)
    expect(past_year("crosses_above")).to be_nil
  end
end
