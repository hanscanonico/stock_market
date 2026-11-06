# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::AssetScope do
  def asset_with_bars_until(date)
    create(:stock).tap do |asset|
      [date - 1, date].each { |day| create(:stock_value, asset: asset, date: day) }
    end
  end

  it "scans an asset with a bar in the last 10 days" do
    fresh = asset_with_bars_until(Date.current - 10)

    expect(described_class.for("stock")).to include(fresh)
  end

  it "leaves out an asset whose newest bar is older, such as a retired symbol" do
    retired = asset_with_bars_until(Date.current - 11)

    expect(described_class.for("all")).not_to include(retired)
  end
end
