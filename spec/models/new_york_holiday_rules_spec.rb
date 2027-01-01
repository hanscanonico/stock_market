# frozen_string_literal: true

require "rails_helper"

RSpec.describe NewYorkHolidayRules do
  def on(year) = described_class.on(year).transform_values(&:iso8601)

  it "gives the days of the exchange's published calendar" do
    known = NewYorkSession::HOLIDAYS.select { |date, _| date.year.in?([2027, 2028]) }

    expect([2027, 2028].flat_map { described_class.on(it).invert.to_a }).to match_array(known.to_a)
  end

  it "moves a weekend's holiday to the weekday beside it, but for a Saturday's New Year's Day", :aggregate_failures do
    expect(on(2021)).to include(independence: "2021-07-05", christmas: "2021-12-24")
    expect(on(2022)).not_to have_key(:new_year)
    expect(on(2023)).to include(new_year: "2023-01-02", juneteenth: "2023-06-19")
  end

  it "counts each day from the year it began, and Memorial Day on May 30 before 1971", :aggregate_failures do
    expect(on(1997).keys).not_to include(:martin_luther_king)
    expect(on(1998)).to include(martin_luther_king: "1998-01-19")
    expect(on(1970).keys).not_to include(:presidents)
    expect(on(1971)).to include(presidents: "1971-02-15", memorial: "1971-05-31")
    expect(on(1964)).to include(memorial: "1964-05-29")
    expect(on(2021).keys).not_to include(:juneteenth)
  end

  it "takes Good Friday from the date of Easter", :aggregate_failures do
    expect(%w[1950 1954 2000 2019 2038].map { on(it.to_i)[:good_friday] })
      .to eq(%w[1950-04-07 1954-04-16 2000-04-21 2019-04-19 2038-04-23])
  end
end
