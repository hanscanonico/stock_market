# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::LargestMoveSinceService do
  let(:today) { Date.new(2026, 12, 23) }
  let(:stock) { create(:stock) }

  # Closes at 100, except the days whose change is given: each comes back to 100 with the opposite move on the next.
  def moved(changes, from: Date.new(2024, 1, 1), except: [])
    dates = (from..Date.new(2026, 12, 22)).select(&:on_weekday?) - except
    seed_asset_values(stock, dates) { |date, _i| { close: 100 + changes.fetch(date, 0) } }
  end

  def since(change, on: today) = described_class.call(asset: stock, change: change, on: on)
  def day(date, change) = described_class::Since.new(date: date, change: change)

  it "names the last day that fell or rose as much", :aggregate_failures do
    moved({ Date.new(2024, 8, 5) => -9.0, Date.new(2025, 4, 4) => -5.0, Date.new(2025, 11, 20) => -3.0 })

    expect(since(-2.5)).to eq(day(Date.new(2025, 11, 20), -3.0))
    expect(since(-3.0)).to eq(day(Date.new(2025, 11, 20), -3.0))
    expect(since(-4.2)).to eq(day(Date.new(2025, 4, 4), -5.0))
    # The day after a fall of 5% rises by 5.26%, and after one of 9%, by 9.89%.
    expect(since(4.2)).to eq(day(Date.new(2025, 4, 7), 5.26))
    expect(since(6.0)).to eq(day(Date.new(2024, 8, 6), 9.89))
  end

  it "says so if no day of our closes did", :aggregate_failures do
    moved({ Date.new(2025, 4, 4) => -5.0 })

    expect(since(-5.01)).to eq(day(Date.new(2024, 1, 1), nil))
    expect(since(-5.0)).to eq(day(Date.new(2025, 4, 4), -5.0))
  end

  it "says nothing of small moves, nor of one matched in the last month", :aggregate_failures do
    moved({ Date.new(2025, 4, 4) => -5.0, Date.new(2026, 11, 24) => -3.0 })

    expect(since(-0.99)).to be_nil
    expect(since(nil)).to be_nil
    expect(since(-2.0)).to be_nil
    expect(since(-2.0, on: Date.new(2026, 12, 24))).to eq(day(Date.new(2026, 11, 24), -3.0))
    expect(since(-4.0)).to eq(day(Date.new(2025, 4, 4), -5.0))
  end

  it "compares a stored day with those before it" do
    moved({ Date.new(2025, 4, 4) => -5.0, Date.new(2026, 12, 22) => -4.0 })

    expect(since(-4.0, on: Date.new(2026, 12, 22))).to eq(day(Date.new(2025, 4, 4), -5.0))
  end

  it "counts an earlier day that moved exactly as much as the stored one" do
    moved({ Date.new(2024, 8, 5) => -5.0, Date.new(2025, 4, 4) => -4.0, Date.new(2026, 12, 22) => -4.0 })

    expect(since(-4.0, on: Date.new(2026, 12, 22))).to eq(day(Date.new(2025, 4, 4), -4.0))
  end

  it "says nothing of a stored day that another matched exactly in the last month" do
    moved({ Date.new(2025, 4, 4) => -5.0, Date.new(2026, 12, 10) => -4.0, Date.new(2026, 12, 22) => -4.0 })

    expect(since(-4.0, on: Date.new(2026, 12, 22))).to be_nil
  end

  it "leaves out a close of zero" do
    moved({ Date.new(2025, 4, 4) => -100.0 })

    expect(since(-5.0)).to eq(day(Date.new(2024, 1, 1), nil))
  end

  it "waits for a year of closes" do
    moved({}, from: Date.new(2026, 1, 5))

    expect(since(-8.0)).to be_nil
  end

  it "takes no move from closes with missing days between them" do
    missing = (Date.new(2025, 6, 2)..Date.new(2025, 6, 13)).to_a
    moved({ Date.new(2025, 5, 30) => 20.0 }, except: missing)

    expect(since(-9.0)).to eq(day(Date.new(2024, 1, 1), nil))
  end

  it "reads the closes once per sync", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    moved({ Date.new(2025, 4, 4) => -5.0 })
    stock.update!(last_synced_at: Time.utc(2026, 12, 23, 4))
    since(-2.0)
    stock.asset_values.where(date: Date.new(2025, 4, 4)).update_all(close: 100)

    expect(since(-2.0)).to eq(day(Date.new(2025, 4, 4), -5.0))
    stock.update!(last_synced_at: Time.utc(2026, 12, 24, 4))
    expect(since(-2.0)).to eq(day(Date.new(2024, 1, 1), nil))
  end
end
