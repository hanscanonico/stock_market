# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::ExamplePlan do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to Time.utc(2026, 12, 23, 17) }

  it "tells what the simulation opens on, with the last close of each month", :aggregate_failures do
    days = [Date.new(2026, 10, 23), Date.new(2026, 10, 30), Date.new(2026, 11, 23), Date.new(2026, 12, 22)]
    seed_asset_values(create(:etf, symbol: "SPY"), days) { |_date, i| { close: [100, 110, 200, 400][i] } }
    plan = described_class.build

    expect(plan).to have_attributes(amount: 200.0, invested: 400.0, worth: 1_200.0, worth_waiting: 400.0, start: days.first)
    expect(plan.asset.symbol).to eq("SPY")
    expect(plan.chart.readings.map { [it.date, it.amounts] })
      .to eq([[days[1], [220.0, 200.0]], [days[2], [600.0, 400.0]], [days[3], [1_200.0, 400.0]]])
  end

  it "is absent without prices", :aggregate_failures do
    expect(described_class.build).to be_nil

    create(:etf, symbol: "SPY")
    expect(described_class.build).to be_nil
  end
end
