# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ChartRange do
  let(:returns) do
    [{ key: "1w", from: Date.new(2026, 12, 16) }, { key: "1y", from: Date.new(2025, 12, 23) }, { key: "5y" }]
  end

  def range(asked, returns: self.returns) = described_class.new(asked, returns: returns)

  it "starts at the close that the period's return counts from", :aggregate_failures do
    expect(range("1w")).to have_attributes(key: "1w", start_date: Date.new(2026, 12, 16))
    expect(range("1Y")).to have_attributes(key: "1y", start_date: Date.new(2025, 12, 23))
  end

  it "has no start for all prices" do
    expect(range("all")).to have_attributes(key: "all", start_date: nil)
  end

  it "comes to a year for an unknown period, and for one that starts before the first price" do
    expect(["5y", "2y", "", nil, ["1w"], "0"].map { |asked| range(asked).key }).to all(eq("1y"))
  end

  it "comes to all prices without a year of them, or without any", :aggregate_failures do
    expect(range("1y", returns: returns.first(1))).to have_attributes(key: "all", start_date: nil)
    expect(range("1w", returns: nil)).to have_attributes(key: "all", start_date: nil)
  end
end
