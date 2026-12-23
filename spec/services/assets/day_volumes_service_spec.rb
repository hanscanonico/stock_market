# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::DayVolumesService do
  let(:index) { create(:index, symbol: "^GSPC") }
  let(:sessions) { (Date.new(2026, 1, 5)..Date.new(2026, 2, 27)).select(&:on_weekday?) }

  def seed(volumes) = seed_asset_values(index, sessions.first(volumes.size)) { |_date, i| { close: 100.0, volume: volumes[i] } }
  def call(*dates) = described_class.call(symbol: "^GSPC", dates: dates)

  it "compares the volume of a day with the average of the 20 sessions before" do
    seed([900, *([100] * 10), *([300] * 10), 500, 200])

    expect(call(sessions[21])).to eq(sessions[21] => 2.5)
  end

  it "leaves out a day with too few sessions before, with no volume, or without a session", :aggregate_failures do
    seed([*([100] * 20), 150, 0, 100])

    expect(call(sessions[19], sessions[20], sessions[21], sessions[22], Date.new(2026, 1, 10))).to eq(sessions[20] => 1.5)
    expect(described_class.call(symbol: "^FCHI", dates: [sessions[20]])).to be_nil
  end
end
