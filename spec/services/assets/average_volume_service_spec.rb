# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::AverageVolumeService do
  let(:stock) { create(:stock) }

  def seed_volumes(*volumes)
    seed_asset_values(stock, Array.new(volumes.size) { |i| Date.new(2026, 10, 1) + i }) { |_date, i| { close: 100, volume: volumes[i] } }
  end

  it "is the mean of the last fifty sessions" do
    seed_volumes(*[90_000] * 10, *[1_000, 3_000] * 25)

    expect(described_class.call(asset: stock)).to eq(2_000)
  end

  it "leaves out the days without a trade" do
    seed_volumes(*[2_000] * 50, 0, 0)

    expect(described_class.call(asset: stock)).to eq(2_000)
  end

  it "waits for fifty sessions" do
    seed_volumes(*[1_000] * 49)

    expect(described_class.call(asset: stock)).to be_nil
  end
end
