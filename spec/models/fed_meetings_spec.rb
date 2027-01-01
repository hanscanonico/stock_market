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
    expect(decision("2015-01-28")).to have_attributes(kind: :held, rate: 0.25)
    expect(decision("2015-12-16")).to have_attributes(kind: :raised, rate: 0.5)
    expect(decision("2020-03-15")).to have_attributes(kind: :cut, rate: 0.25)
    expect(decision("2026-12-09")).to have_attributes(kind: :raised, rate: 4.25)
  end

  describe "the changes since 1994" do
    def dates(decisions) = decisions.map { it.date.iso8601 }

    it "holds each rise and cut in order, one target until December 2008, then the top of the range", :aggregate_failures do
      changes = described_class.changes

      expect(dates(changes)).to eq(dates(changes).uniq.sort)
      expect(changes.first).to have_attributes(date: Date.new(1992, 9, 4), kind: :cut, rate: 3.0)
      expect(changes.count { it.date.year.between?(1994, 2014) }).to eq(60)
      expect(changes.find { it.date == Date.new(2008, 12, 16) }).to have_attributes(rate: 0.25, previous: 1.0)
      expect(described_class::UPPER_BEFORE_2015).to eq(0.25)
    end

    it "keeps every decision since 2015, and only those, where the Fed decision days read them", :aggregate_failures do
      expect(described_class::ALL.first).to have_attributes(date: Date.new(2015, 1, 28), previous: 0.25, kind: :held)
      expect(described_class::ALL.map(&:date).min.year).to eq(2015)
    end

    it "dates the changes made between meetings" do
      expect(dates(described_class.changes)).to include("1994-04-18", "1998-10-15", "2001-01-03", "2001-04-18",
                                                        "2001-09-17", "2008-01-22", "2008-10-08", "2020-03-03",
                                                        "2020-03-15")
    end

    it "finds each turn, the first rise of 1994 after the cut of 1992 included" do
      expect(described_class.turns.select { it.date.year < 2027 }.map { [it.date.iso8601, it.kind] }).to eq(
        [["1994-02-04", :raised], ["1995-07-06", :cut], ["1997-03-25", :raised], ["1998-09-29", :cut],
         ["1999-06-30", :raised], ["2001-01-03", :cut], ["2004-06-30", :raised], ["2007-09-18", :cut],
         ["2015-12-16", :raised], ["2019-07-31", :cut], ["2022-03-16", :raised], ["2024-09-18", :cut],
         ["2026-09-16", :raised]]
      )
    end
  end

  it "gives a range's width from the day the Fed set its first range", :aggregate_failures do
    expect(described_class.range_width_on(Date.new(2008, 12, 15))).to be_nil
    expect(described_class.range_width_on(Date.new(2008, 12, 16))).to eq(0.25)
  end
end
