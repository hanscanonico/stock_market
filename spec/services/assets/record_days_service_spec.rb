# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::RecordDaysService do
  let(:stock) { create(:stock, symbol: "MC.PA", currency: "EUR") }
  let(:index) { create(:index, symbol: "^FCHI") }

  # { "2026-04-01" => 100.0 }, or [100.0, 0] with a volume.
  def seed(asset, bars)
    seed_asset_values(asset, bars.keys.map(&:to_date)) { |_date, i| %i[close volume].zip(Array(bars.values[i])).to_h.compact }
    asset.refresh_price_cache!
  end

  def result(bars)
    seed(stock, bars)
    seed(index, bars.keys.index_with { 8000.0 })
    described_class.call(symbol: "MC.PA", market: "^FCHI")
  end

  def dates(days) = days.map { |day| day.date.iso8601 }

  it "leaves out a day without trading, and a price of zero", :aggregate_failures do
    found = result("2026-04-02" => 100.0, "2026-04-03" => [98.0, 0], "2026-04-07" => 90.0, "2026-04-08" => 0.0, "2026-04-09" => 99.0)

    expect(found.worst.map { |day| [day.date.iso8601, day.change] }).to eq([["2026-04-07", -10]])
    expect(found.best.map { |day| [day.date.iso8601, day.change] }).to eq([["2026-04-09", 10]])
  end

  it "takes the worst and the best day of the last 12 months, from the day after the same date", :aggregate_failures do
    found = result("2025-04-07" => 100.0, "2025-04-08" => 50.0, "2025-04-09" => 45.0, "2025-04-10" => 54.0, "2026-04-08" => 54.0)
    expect(dates([found.worst_day, found.best_day])).to eq(%w[2025-04-09 2025-04-10])
    expect(dates(found.worst)).to eq(%w[2025-04-08 2025-04-09])
  end

  it "puts the older of two equal days first" do
    found = result("2026-04-01" => 100.0, "2026-04-02" => 90.0, "2026-04-03" => 100.0, "2026-04-07" => 90.0)

    expect(dates(found.worst)).to eq(%w[2026-04-02 2026-04-07])
  end
end
