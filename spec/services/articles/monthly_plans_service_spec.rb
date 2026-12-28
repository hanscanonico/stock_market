# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::MonthlyPlansService do
  include ActiveSupport::Testing::TimeHelpers

  let(:start) { "2024-01-01" }

  # Bitcoin trades at the weekend, and the fund's market was closed on April 1, a Monday.
  before do
    travel_to(Date.new(2024, 4, 2))
    seed_asset_values(create(:etf, symbol: "FUND"), (Date.new(2024, 1, 1)..Date.new(2024, 3, 29)).select(&:on_weekday?)) { { close: 50 } }
    seed_asset_values(create(:crypto, symbol: "COIN-USD"), (Date.new(2024, 1, 1)..Date.new(2024, 4, 1)).to_a) do |date|
      { close: date < Date.new(2024, 3, 30) ? 10 : 90 }
    end
  end

  def plans(*symbols) = described_class.call(symbols: symbols, amount: 100, start_date: start)

  it "values each plan at its own last close, after as many purchases", :aggregate_failures do
    expect(plans("COIN-USD", "FUND").map { [it.series.symbol, it.as_of] })
      .to eq([["COIN-USD", Date.new(2024, 4, 1)], ["FUND", Date.new(2024, 3, 29)]])
    expect(plans("COIN-USD", "FUND").flat_map(&:rows).map { [it.invested, it.value.to_f.round(2)] }).to eq([[400, 2800], [400, 400]])
  end

  it "gives the amounts of the simulation that it opens" do
    symbols = { asset_symbol: "COIN-USD", comparison_asset_symbol: "FUND" }
    simulation = Investments::SimulationPage.build(params: ActionController::Parameters.new(amount: "100", start_date: start, **symbols))

    expect(plans("COIN-USD", "FUND").flat_map(&:rows).map { [it.invested, it.value] })
      .to eq(simulation.sides.map { it.result.values_at(:total_invested, :final_value) })
  end

  it "leaves out what has no prices from that date, and is empty without the first", :aggregate_failures do
    create(:stock, symbol: "NEW")

    expect(plans("FUND", "NEW").map { it.series.symbol }).to eq(["FUND"])
    expect(plans("NEW", "FUND")).to eq([])
    expect(plans("UNKNOWN")).to eq([])
  end

  it "leaves out what is no longer quoted, whose plan would be worth something else today" do
    travel_to(Date.new(2024, 4, 9))
    seed_asset_values(Asset.find_by!(symbol: "FUND"), [Date.new(2024, 4, 8)]) { { close: 50 } }
    travel_to(Date.new(2024, 4, 12))

    expect(plans("FUND", "COIN-USD").map { it.series.symbol }).to eq(["FUND"])
  end
end
