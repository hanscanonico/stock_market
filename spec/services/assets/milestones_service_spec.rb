# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::MilestonesService do
  subject(:result) { described_class.call(symbol: "^GSPC", from: 1_000, step: 1_000) }

  let(:index) { create(:index, symbol: "^GSPC") }

  def seed(*closes)
    seed_asset_values(index, closes.each_index.map { |i| Date.new(2024, 1, 1) + i }) { |_date, i| { close: closes[i] } }
  end

  def milestones = result.milestones.map { |milestone| [milestone.level, milestone.reached_on.day, milestone.last_below_on&.day] }

  it "gives the first close at each level or above it, and the last close below it since", :aggregate_failures do
    seed(900, 1_000, 999.5, 1_500, 2_100, 1_900, 3_050, 2_999, 2_100)

    expect(milestones).to eq([[1_000, 2, 3], [2_000, 5, 6], [3_000, 7, 9]])
    expect(result).to have_attributes(last_date: Date.new(2024, 1, 9), last_close: 2_100)
  end

  it "dates two levels passed at once on the same day, and has no close below a level that held" do
    seed(900, 2_500, 2_600)

    expect(milestones).to eq([[1_000, 2, nil], [2_000, 2, nil]])
  end

  it "does not count a close exactly at the level as below it" do
    seed(900, 1_100, 950, 1_200, 1_000)

    expect(milestones).to eq([[1_000, 2, 3]])
  end

  it "starts again after a hole in the history" do
    seed(900, 1_100, 1_900)
    seed_asset_values(index, [Date.new(2024, 3, 1), Date.new(2024, 3, 2)]) { |_date, i| { close: [1_950, 2_100][i] } }

    expect(milestones).to eq([[2_000, 2, nil]])
  end

  it "leaves out a level that the first close already passed" do
    seed(1_200, 900, 1_300, 2_000)

    expect(milestones).to eq([[2_000, 4, nil]])
  end

  it "has no result below the first level, or without the asset", :aggregate_failures do
    expect(described_class.call(symbol: "^FCHI", from: 1_000, step: 1_000)).to be_nil
    seed(900, 999.99)
    expect(result).to be_nil
  end
end
