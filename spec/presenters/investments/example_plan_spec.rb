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

  context "with a price newer than the last close" do
    include_context "with live quotes"

    def last_readings(*closes)
      days = [Date.new(2026, 10, 23), Date.new(2026, 11, 23), Date.new(2026, 12, 22)].first(closes.size)
      seed_asset_values(create(:etf, symbol: "SPY", currency: "USD"), days) { |_date, i| { close: closes[i] } }
      publish(live_quote("SPY", price: 300.0, previous_close: closes.last))
      plan = described_class.build
      expect(plan).to have_attributes(worth: 900.0, invested: 400.0)
      plan.chart.readings.last(2).map { [it.date, it.amounts] }
    end

    it "ends the chart on the amounts it tells" do
      expect(last_readings(100, 200, 400)).to eq([[Date.new(2026, 11, 23), [600.0, 400.0]], [Date.new(2026, 12, 23), [900.0, 400.0]]])
    end

    it "adds the month that has no close yet" do
      expect(last_readings(100, 200)).to eq([[Date.new(2026, 11, 23), [600.0, 400.0]], [Date.new(2026, 12, 23), [900.0, 400.0]]])
    end
  end

  it "is absent without prices", :aggregate_failures do
    expect(described_class.build).to be_nil

    create(:etf, symbol: "SPY")
    expect(described_class.build).to be_nil
  end
end
