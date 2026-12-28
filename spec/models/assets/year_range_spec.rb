# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::YearRange do
  let(:stock) { create(:stock) }
  let(:last_date) { Date.current - 1 }

  def range_for(closes_by_age)
    ages = closes_by_age.keys.sort.reverse
    seed_asset_values(stock, ages.map { |age| last_date - age }) { |_date, i| { close: closes_by_age[ages[i]] } }
    described_class.for(stock.reload)
  end

  it "spans the closes of the year up to the last bar" do
    range = range_for(366 => 900.0, 365 => 90.0, 200 => 80.0, 100 => 125.0, 0 => 100.0)

    expect(range).to have_attributes(low: 80, high: 125, position: :between, percent_below_high: 20)
  end

  it "counts the last close as the high once it reaches it" do
    expect(range_for(360 => 90.0, 100 => 125.0, 0 => 125.0)).to have_attributes(high: 125, position: :at_high)
  end

  it "counts the last close as the low once it reaches it" do
    expect(range_for(360 => 90.0, 100 => 80.0, 0 => 72.0))
      .to have_attributes(low: 72, position: :at_low, percent_below_high: 20)
  end

  it "says that a newer price has passed one of its ends" do
    range_for(360 => 90.0, 100 => 80.0, 0 => 85.0)

    expect([90.01, 79.99].map { |price| described_class.for(stock, price: price).position }).to eq(%i[above_high below_low])
  end

  it "waits for a year of closes" do
    expect(range_for(100 => 90.0, 0 => 100.0)).to be_nil
  end

  it "has none without a bar" do
    expect(described_class.for(stock)).to be_nil
  end

  it "spans closes under a cent" do
    expect(range_for(360 => 0.007, 100 => 0.002868, 0 => 0.0035))
      .to have_attributes(low: 0.002868.to_d, high: 0.007.to_d, position: :between, percent_below_high: 50)
  end

  context "with an asset that stopped trading" do
    let(:last_date) { Asset.stale_cutoff - 1 }

    it "has none, because its last 52 weeks are not the reader's" do
      expect(range_for(360 => 90.0, 0 => 100.0)).to be_nil
    end
  end
end
