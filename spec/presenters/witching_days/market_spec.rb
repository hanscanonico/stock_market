# frozen_string_literal: true

require "rails_helper"

RSpec.describe WitchingDays::Market do
  let(:dates) { [Date.new(2018, 12, 21), Date.new(2019, 3, 15), Date.new(2020, 3, 20), Date.new(2020, 6, 19), Date.new(2020, 9, 18)] }
  let(:moves) do
    changes = [-2.0, 1.0, -4.0, 1.0].map { |day| Assets::EventDaysService::Row.new(day: day, after: day * 2, yield_change: nil) }
    Assets::EventDaysService::Result.new(last_date: Date.new(2020, 6, 19), rows: dates.zip(changes).to_h.compact, any_day: nil, any_after: nil)
  end

  def market(volumes) = described_class.new(key: "paris", index_name: "CAC 40", dates: dates, moves: moves, volumes: volumes)

  it "sums up each decade, with the median volume", :aggregate_failures do
    groups = market(dates[0] => 1.5, dates[1] => 2.5, dates[2] => 3.0).decades

    expect(groups.map(&:decade)).to eq([2010, 2020])
    expect(groups.map(&:volume)).to eq([2.0, 3.0])
    expect(groups.map { |group| [group.day.total, group.day.average, group.after.average] }).to eq([[2, -0.5, -1.0], [2, -1.5, -3.0]])
  end

  it "has no volume if none is known, and lists the days since a year, newest first", :aggregate_failures do
    paris = market({})

    expect(paris.all).to have_attributes(volume: nil, decade: nil)
    expect(paris.years_since(2019).transform_values { |days| days.map(&:date) }).to eq(2020 => [dates[3], dates[2]], 2019 => [dates[1]])
    expect(paris.upcoming).to eq([dates[4]])
    expect(paris.next_year).to eq(2020)
  end
end
