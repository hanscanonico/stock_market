# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::AverageVolumeService do
  let(:stock) { create(:stock) }
  let(:first_day) { Date.new(2026, 10, 1) }

  def seed_volumes(*volumes)
    seed_asset_values(stock, Array.new(volumes.size) { |i| first_day + i }) { |_date, i| { close: 100, volume: volumes[i] } }
  end

  def average(before: first_day + 60) = described_class.call(asset: stock, before: before)

  it "is the mean of the last fifty sessions" do
    seed_volumes(*[90_000] * 10, *[1_000, 3_000] * 25)

    expect(average).to eq(2_000)
  end

  it "leaves out the day it is compared with, and those after it" do
    seed_volumes(*[2_000] * 50, 90_000, 90_000)

    expect(average(before: first_day + 50)).to eq(2_000)
  end

  it "is kept for each day it is compared with", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    stock.update!(last_synced_at: Time.current)
    seed_volumes(*[2_000] * 50, 52_000)

    expect(average(before: first_day + 50)).to eq(2_000)
    expect(average(before: first_day + 51)).to eq(3_000)
  end

  it "leaves out the days without a trade" do
    seed_volumes(*[2_000] * 50, 0, 0)

    expect(average).to eq(2_000)
  end

  it "waits for fifty sessions" do
    seed_volumes(*[1_000] * 49)

    expect(average).to be_nil
  end
end
