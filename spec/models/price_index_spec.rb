# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceIndex do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.zone.local(2026, 1, 14)) }

  it "has none for a currency without a series, nor before a month is stored", :aggregate_failures do
    expect(described_class.for("USD")).to be_nil
    store_us_prices(Date.new(2025, 9), [100])

    expect(described_class.for("EUR")).to be_nil
    expect(described_class.for(nil)).to be_nil
    expect(described_class.for("USD").level(Date.new(2025, 9, 30))).to eq(100.0)
  end

  it "leaves out the months before the first and after the last", :aggregate_failures do
    store_us_prices(Date.new(2025, 8), [100, 101])
    index = described_class.for("USD")

    expect([index.first_month, index.last_month]).to eq([Date.new(2025, 8), Date.new(2025, 9)])
    expect([Date.new(2025, 7, 31), Date.new(2025, 8, 1), Date.new(2025, 10, 1)].map { index.level(it) }).to eq([nil, 100.0, nil])
  end

  it "gives a month that was never published the level of the one before", :aggregate_failures do
    store_us_prices(Date.new(2025, 8), [100, 101, nil, nil, 104])
    index = described_class.for("USD")

    expect(index.level(Date.new(2025, 11, 15))).to eq(101.0)
    expect(index.skipped_months).to eq([Date.new(2025, 10), Date.new(2025, 11)])
  end

  it "has none while a month is missing, as in a first fill that stopped" do
    store_us_prices(Date.new(2025, 8), [100])
    store_us_prices(Date.new(2025, 10), [102])

    expect(described_class.for("USD")).to be_nil
  end

  it "has none once the newest month is more than four months old, as after a first fill up to 1956", :aggregate_failures do
    store_us_prices(Date.new(2025, 9), [100])
    expect(described_class.for("USD")).to be_present

    travel_to(Time.zone.local(2026, 2, 1)) { expect(described_class.for("USD")).to be_nil }
  end

  it "is read on the day its newest figure was stored" do
    travel_to(Time.zone.local(2025, 12, 1)) { create(:consumer_price, month: Date.new(2025, 9)) }
    travel_to(Time.zone.local(2025, 12, 18)) { create(:consumer_price, month: Date.new(2025, 10)) }

    expect(described_class.for("USD").read_on).to eq(Date.new(2025, 12, 18))
  end

  it "changes its fingerprint with any level" do
    store_us_prices(Date.new(2025, 12), [100])
    before = described_class.for("USD").fingerprint
    ConsumerPrice.update_all(level: 100.5)

    expect(described_class.for("USD").fingerprint).not_to eq(before)
  end
end
