# frozen_string_literal: true

require "rails_helper"

RSpec.describe FedMeetings do
  def decision(date) = described_class::ALL.find { |meeting| meeting.date == Date.iso8601(date) }

  it "holds every decision in order, on a weekday but for the Sunday of March 2020", :aggregate_failures do
    dates = described_class::ALL.map(&:date)

    expect(dates).to eq(dates.uniq.sort)
    expect(dates.select(&:on_weekend?)).to eq([Date.new(2020, 3, 15)])
    expect(dates.group_by(&:year).transform_values(&:size).except(2020, 2027).values.uniq).to eq([8])
  end

  it "dates each cut, and counts 22 hikes up to the end of 2026", :aggregate_failures do
    known = described_class::ALL.select { |meeting| meeting.date.year < 2027 }.group_by(&:kind)

    expect(known[:raised].size).to eq(22)
    expect(known[:cut].map { |meeting| meeting.date.iso8601 }).to eq(
      %w[2019-07-31 2019-09-18 2019-10-30 2020-03-03 2020-03-15 2024-09-18 2024-11-07 2024-12-18 2025-09-17 2025-10-29 2025-12-10]
    )
  end

  it "tells a hike, a hold and a cut from the range before", :aggregate_failures do
    expect(decision("2015-01-28")).to have_attributes(kind: :held, lower: 0.0, upper: 0.25)
    expect(decision("2015-12-16")).to have_attributes(kind: :raised, lower: 0.25, upper: 0.5)
    expect(decision("2020-03-15")).to have_attributes(kind: :cut, lower: 0.0, upper: 0.25)
    expect(decision("2026-12-09")).to have_attributes(kind: :raised, lower: 4.0, upper: 4.25)
  end

  it "says nothing of a decision that isn't known yet, nor of the one after it", :aggregate_failures do
    waiting = described_class::Decision.new(date: Date.new(2027, 1, 27), upper: nil, previous: 4.25)

    expect(waiting.kind).to be_nil
    expect(waiting.with(upper: 4.25, previous: nil).kind).to be_nil
  end
end
