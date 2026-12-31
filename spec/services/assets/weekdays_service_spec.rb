# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::WeekdaysService do
  # Changes in percent of the five sessions that start on +monday+.
  def week(monday, *changes) = changes.each_with_index.to_h { |change, index| [Date.iso8601(monday) + index, change] }

  def seed(changes)
    close = 100.0
    closes = changes.sort.to_h.transform_values { |change| close *= 1 + (change / 100.0) }
    seed_asset_values(create(:index, symbol: "^GSPC"), closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def result(from: nil, to: nil) = described_class.call(symbol: "^GSPC", from: from, to: to)
  def averages(window) = window.weekdays.transform_values { |changes| changes.average.round(2) }

  context "with a week in each period" do
    # Unchanged Fridays every four weeks keep the history without a hole.
    let(:fridays) { (Date.new(2003, 1, 3)..Date.new(2025, 12, 26)).step(28).index_with(0) }

    before do
      seed(fridays.merge(week("2003-01-06", -10, 0, 0, -1, 0), week("2012-01-09", 2, 0, 0, -1, 0), week("2026-01-05", 10, 0, 0, -1, 0)))
    end

    it "averages each weekday over the whole history, the last 20 years and the last 10", :aggregate_failures do
      expect(result.windows.map { |window| window.average(1).round(2) }).to eq([0.67, 6.0, 10.0])
      expect(averages(result.windows.last)).to eq(1 => 10.0, 2 => 0.0, 3 => 0.0, 4 => -1.0, 5 => 0.0)
      expect(result.windows.map { |window| window.weekdays[1].rise_share.round }).to eq([67, 100, 100])
    end

    it "names the best and the worst weekday of a window and the gap between them", :aggregate_failures do
      window = result.windows.second

      expect([window.best, window.worst]).to eq([1, 4])
      expect(window.gap).to be_within(0.001).of(7)
    end
  end

  it "sums up every day together and the usual move in either direction", :aggregate_failures do
    seed({ Date.new(2026, 1, 2) => 0 }.merge(week("2026-01-05", 4, -2, 0, -1, 3)))

    expect(result.windows.first.all_days).to have_attributes(total: 5, rise_share: 40.0, average: be_within(0.001).of(0.8))
    expect(result.usual_move).to be_within(0.001).of(2)
    expect([result.first_date, result.last_date]).to eq([Date.new(2026, 1, 2), Date.new(2026, 1, 9)])
  end

  it "starts where it is told to and leaves Saturdays out", :aggregate_failures do
    seed({ Date.new(2026, 1, 2) => 0, Date.new(2026, 1, 10) => 50 }.merge(week("2026-01-05", 9, 0, 0, 0, 0), week("2026-01-12", 5, 0, 0, 0, 0)))
    first = result(from: Date.new(2026, 1, 5))

    expect(first.first_date).to eq(Date.new(2026, 1, 5))
    expect(first.windows.first.weekdays[1]).to have_attributes(total: 1, average: be_within(0.001).of(5))
    expect(first.windows.first.all_days.total).to eq(9)
  end

  it "ends where it is told to", :aggregate_failures do
    seed({ Date.new(2026, 1, 2) => 0 }.merge(week("2026-01-05", 9, 0, 0, 0, 0), week("2026-01-12", 5, 0, 0, 0, 0)))
    first = result(to: Date.new(2026, 1, 12))

    expect(first.last_date).to eq(Date.new(2026, 1, 12))
    expect(first.windows.first.weekdays[1]).to have_attributes(total: 2, average: be_within(0.001).of(7))
    expect(first.windows.first.all_days.total).to eq(6)
  end

  it "starts after the last hole in the history", :aggregate_failures do
    seed(week("2025-01-06", 1, 1, 1, 1, 1).merge(week("2026-01-05", 9, 0, 0, 0, 0), week("2026-01-12", 5, 0, 0, 0, 0)))

    expect(result.first_date).to eq(Date.new(2026, 1, 5))
    expect(result.windows.first.all_days.total).to eq(9)
  end

  it "has no answer until each weekday has a session", :aggregate_failures do
    seed({ Date.new(2026, 1, 2) => 0 }.merge(week("2026-01-05", 1, 1, 1, 1)))

    expect(result).to be_nil
    expect(described_class.call(symbol: "^FCHI")).to be_nil
  end
end
