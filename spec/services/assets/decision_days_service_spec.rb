# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::DecisionDaysService do
  include ActiveSupport::Testing::TimeHelpers

  let(:decision) { Date.new(2026, 9, 16) }
  let(:index) { create(:index, symbol: "^GSPC") }
  let(:treasury) { create(:interest_rate, symbol: "^TNX") }

  before { travel_to(Time.utc(2026, 10, 1, 9)) }

  def seed(asset, first, closes)
    days = (first..).lazy.reject(&:on_weekend?).first(closes.size)
    seed_asset_values(asset, days) { |_date, i| { close: closes[i] } }
  end

  def call(*dates) = described_class.call(dates: dates.presence || [decision], index: "^GSPC", bond_yield: "^TNX")

  it "compares the close of the day with the one before, then with the fifth after", :aggregate_failures do
    seed(index, Date.new(2026, 9, 14), [100.0, 200.0, 190.0, 1.0, 2.0, 3.0, 4.0, 209.0, 5.0])
    seed(treasury, Date.new(2026, 9, 14), [4.0, 4.9, 5.006, 1.0])

    expect(call.last_date).to eq(Date.new(2026, 9, 24))
    expect(call.rows[decision].to_h).to eq(day: -5.0, after: 10.0, yield_change: 0.106)
  end

  it "reads a decision announced on a Sunday on Monday's session" do
    seed(index, Date.new(2026, 9, 10), [100.0, 100.0, 88.0, 99.0])

    expect(call(Date.new(2026, 9, 13)).rows.transform_values(&:day)).to eq(Date.new(2026, 9, 13) => -12.0)
  end

  it "leaves out a decision whose session is missing" do
    seed(index, Date.new(2026, 9, 14), [100.0, 100.0])
    seed_asset_values(index, [Date.new(2026, 9, 17)]) { { close: 90.0 } }

    expect(call.rows).to be_empty
  end

  it "leaves out a decision to come and one from before the prices", :aggregate_failures do
    seed(index, Date.new(2026, 9, 16), [100.0, 101.0])

    expect(call(decision, Date.new(2026, 9, 17), Date.new(2026, 10, 28)).rows.keys).to eq([Date.new(2026, 9, 17)])
    expect(call(decision, Date.new(2026, 9, 17)).rows.values.first).to have_attributes(after: nil, yield_change: nil)
  end

  it "gives no change of the yield without both of its closes" do
    seed(index, Date.new(2026, 9, 14), [100.0, 100.0, 101.0])
    seed_asset_values(treasury, [Date.new(2026, 9, 14), decision]) { |_date, i| { close: [4.0, 5.0][i] } }

    expect(call.rows[decision].yield_change).to be_nil
  end

  it "sums up every session for comparison", :aggregate_failures do
    seed(index, Date.new(2026, 9, 14), [100.0, 110.0, 99.0, 99.0, 99.0, 99.0, 121.0])

    expect(call.any_day).to have_attributes(total: 6, rise_share: be_within(0.01).of(33.33), average: be_within(0.001).of(3.704))
    expect(call.any_after).to have_attributes(total: 1, average: 10.0)
  end

  it "stores the figures until one of the two assets is synced", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    seed(index, Date.new(2026, 9, 14), [100.0, 100.0, 101.0])
    seed(treasury, Date.new(2026, 9, 14), [4.0, 4.0])
    [index, treasury].each { |asset| asset.update!(last_synced_at: 1.day.ago) }
    expect(call.rows[decision].yield_change).to be_nil

    seed_asset_values(treasury, [decision]) { { close: 4.1 } }
    expect(call.rows[decision].yield_change).to be_nil
    treasury.update!(last_synced_at: Time.current)
    expect(call.rows[decision].yield_change).to eq(0.1)
  end

  it "has nothing to say without prices of the index", :aggregate_failures do
    expect(call).to be_nil
    seed(index, Date.new(2026, 9, 16), [100.0])
    expect(call).to be_nil
  end
end
