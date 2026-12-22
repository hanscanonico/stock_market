# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::PurchaseRecord do
  def row(**figures)
    Arena::PurchaseOutcomesService::Row.new(asset_id: 1, since: Date.new(2026, 11, 2), beat: 0, change: nil,
                                            benchmark: nil, **figures)
  end

  it "averages over the measured purchases, not over the assets" do
    record = described_class.new([row(bought: 4, measured: 3, beat: 1, change: 2, benchmark: 1),
                                  row(bought: 2, measured: 1, beat: 1, change: 10, benchmark: 5),
                                  row(bought: 1, measured: 0, since: Date.new(2026, 10, 28))])

    expect(record).to have_attributes(bought: 7, measured: 4, beat: 2, beat_pct: 50, change: 4, benchmark: 2,
                                      since: Date.new(2026, 10, 28))
  end

  it "has no averages without a measured purchase" do
    expect(described_class.new([])).to have_attributes(bought: 0, beat_pct: nil, change: nil, benchmark: nil)
  end
end
