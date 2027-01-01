# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketHolidays::IndexPage do
  include ActiveSupport::Testing::TimeHelpers

  def page(locale = :en) = described_class.build(locale: locale)
  def new_york(time) = ActiveSupport::TimeZone["America/New_York"].parse(time)
  def listed(calendar) = calendar.days.map { [it.date.iso8601, it.name, it.closes_at&.strftime("%H:%M %Z")] }

  it "lists the closing days and short days of this year and the next, as far as each exchange has published",
     :aggregate_failures do
    travel_to(new_york("2027-01-04 10:00"))
    this_year, next_year = page.calendars

    expect(page.years).to eq([2027, 2028])
    expect(listed(this_year).values_at(0, 1, -3, -2, -1)).to eq(
      [["2027-01-01", :new_year, nil], ["2027-01-18", :martin_luther_king, nil], ["2027-11-25", :thanksgiving, nil],
       ["2027-11-26", :day_after_thanksgiving, "13:00 EST"], ["2027-12-24", :christmas, nil]]
    )
    expect(listed(next_year).select(&:last)).to eq([["2028-07-03", :independence_eve, "13:00 EDT"],
                                                    ["2028-11-24", :day_after_thanksgiving, "13:00 EST"]])
    expect(page(:fr).calendars.map { [it.city, it.year] }).to eq([[:paris, 2027], [:new_york, 2027], [:new_york, 2028]])
    expect(listed(page(:fr).calendars.first).last).to eq(["2027-12-31", :new_years_eve, "14:05 CET"])
    expect(page(:fr).unpublished(ParisSession)).to eq([2028])
    expect(page.next_day(NewYorkSession).date).to eq(Date.new(2027, 1, 18))
  end

  it "keeps today's closing day as the next one, and stops at the last day New York published", :aggregate_failures do
    travel_to(new_york("2027-01-18 20:00"))
    expect(page.next_day(NewYorkSession).date).to eq(Date.new(2027, 1, 18))

    travel_to(new_york("2028-06-01 10:00"))
    expect(page.years).to eq([2028])
    expect(page.calendars.map(&:year)).to eq([2028])
    expect(page(:fr).calendars.map(&:city)).to eq([:new_york])
  end

  it "keeps a short day as the next one until it closes", :aggregate_failures do
    travel_to(new_york("2027-11-26 12:59"))
    expect(page.next_day(NewYorkSession).date).to eq(Date.new(2027, 11, 26))
    travel_to(new_york("2027-11-26 13:00"))
    expect(page.next_day(NewYorkSession).date).to eq(Date.new(2027, 12, 24))
  end

  it "knows the time the top line stops being true: the next close or opening of the exchanges shown", :aggregate_failures do
    travel_to(new_york("2027-01-15 11:00"))
    expect(page.changes_at).to eq(new_york("2027-01-15 16:00"))
    expect(page(:fr).changes_at).to eq(new_york("2027-01-15 11:30"))

    travel_to(new_york("2027-01-15 16:00"))
    expect(page.changes_at).to eq(new_york("2027-01-19 09:30"))

    travel_to(new_york("2027-11-26 09:00"))
    expect(page.changes_at).to eq(new_york("2027-11-26 09:30"))
    travel_to(new_york("2027-11-26 09:30"))
    expect(page.changes_at).to eq(new_york("2027-11-26 13:00"))
  end

  it "has no top line nor calendar past the last day published" do
    travel_to(new_york("2029-03-01 10:00"))

    expect(page).to have_attributes(sessions: [], changes_at: nil, years: [], calendars: [])
  end
end
