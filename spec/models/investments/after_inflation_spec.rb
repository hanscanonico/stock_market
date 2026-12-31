# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::AfterInflation do
  def index(levels, skipped: [])
    PriceIndex.new(levels.transform_keys { Date.new(*it) }, read_on: Date.new(2026, 12, 18), skipped_months: skipped)
  end

  def after_inflation(purchases, valued_on:, value:, index: self.index({ [2026, 1] => 100.0, [2026, 2] => 125.0, [2026, 3] => 200.0 }))
    described_class.of(index: index, amount: 100.0, purchases: purchases, valued_on: valued_on, value: value)
  end

  it "counts each amount in the dollars of the month valued", :aggregate_failures do
    real = after_inflation([Date.new(2026, 1, 15), Date.new(2026, 2, 15)], valued_on: Date.new(2026, 2, 28), value: 300.0)

    expect([real.month, real.invested, real.value]).to eq([Date.new(2026, 2), 225.0, 300.0])
    expect(real.gain_percent.round(6)).to eq(33.333333)
    expect([real.unpublished, real.skipped, real.read_on]).to eq([false, [], Date.new(2026, 12, 18)])
  end

  it "counts the months after the last published as no inflation", :aggregate_failures do
    real = after_inflation([Date.new(2026, 2, 2), Date.new(2026, 4, 2)], valued_on: Date.new(2026, 4, 20), value: 250.0)

    expect([real.month, real.invested, real.value, real.unpublished]).to eq([Date.new(2026, 3), 260.0, 250.0, true])
  end

  it "says which months never published it used" do
    skipped = index({ [2026, 1] => 100.0, [2026, 3] => 110.0 }, skipped: [Date.new(2026, 2)])
    real = after_inflation([Date.new(2026, 2, 2)], valued_on: Date.new(2026, 3, 2), value: 100.0, index: skipped)

    expect([real.invested, real.skipped]).to eq([110.0, [Date.new(2026, 2)]])
  end

  it "has no figure for a purchase before the first month" do
    expect(after_inflation([Date.new(2025, 12, 31)], valued_on: Date.new(2026, 3, 2), value: 100.0)).to be_nil
  end
end
