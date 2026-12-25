# frozen_string_literal: true

require "rails_helper"

RSpec.describe NewYorkSession do
  def new_york(text) = ActiveSupport::TimeZone["America/New_York"].parse(text)
  def session_at(text) = described_class.current_or_next(new_york(text))

  it "stays on the session under way until its close", :aggregate_failures do
    expect(session_at("2026-12-28 15:59").date).to eq(Date.new(2026, 12, 28))
    expect(session_at("2026-12-28 16:00").date).to eq(Date.new(2026, 12, 29))
  end

  it "ends a short day at 1 PM, then waits for the holiday and the weekend to pass", :aggregate_failures do
    expect(session_at("2026-12-24 12:59")).to have_attributes(date: Date.new(2026, 12, 24), early_close?: true, holiday: nil)
    expect(session_at("2026-12-24 13:00")).to have_attributes(date: Date.new(2026, 12, 28), early_close?: false, holiday: Date.new(2026, 12, 25), holiday_name: :christmas)
  end

  it "names the holiday under way until midnight in New York", :aggregate_failures do
    expect(session_at("2027-01-18 10:00").holiday_name).to eq(:martin_luther_king)
    expect(session_at("2027-01-18 20:00").holiday_name).to eq(:martin_luther_king)
    expect(session_at("2027-01-19 00:00").holiday).to be_nil
  end

  it "names no holiday that is over" do
    expect(session_at("2026-12-26 10:00")).to have_attributes(date: Date.new(2026, 12, 28), holiday: nil)
  end

  it "is open from 9:30 AM to the close only", :aggregate_failures do
    session = session_at("2026-12-28 08:00")
    expect(session.open?(new_york("2026-12-28 09:29"))).to be(false)
    expect(session.open?(new_york("2026-12-28 09:30"))).to be(true)
    expect(session.open?(new_york("2026-12-28 16:00"))).to be(false)
  end

  it "finds the last trading day across a holiday and a weekend", :aggregate_failures do
    expect(described_class.last_trading_day(Date.new(2026, 12, 24))).to eq(Date.new(2026, 12, 24))
    expect(described_class.last_trading_day(Date.new(2026, 12, 27))).to eq(Date.new(2026, 12, 24))
  end

  it "knows nothing past the published calendar", :aggregate_failures do
    expect(session_at("2028-12-29 15:00").date).to eq(Date.new(2028, 12, 29))
    expect(session_at("2028-12-29 16:00")).to be_nil
  end

  describe "the days entered" do
    let(:known) { Date.new(2026, 12, 24)..described_class::LAST_KNOWN_DAY }
    let(:years) { known.begin.year..known.end.year }

    def nth(count, weekday, year, month) = (Date.new(year, month, 1)..).lazy.select { |day| day.wday == weekday }.first(count).last

    # The exchange observes a Saturday's holiday on Friday, unless that ends a year, and a Sunday's on Monday.
    def observed(date)
      return date + 1 if date.sunday?

      date.saturday? ? (date - 1 if date.month > 1) : date
    end

    # Gauss's method, right from 1982 to 2048.
    def easter(year)
      moon = ((19 * (year % 19)) + 24) % 30
      Date.new(year, 3, 22) + moon + (((2 * (year % 4)) + (4 * (year % 7)) + (6 * moon) + 5) % 7)
    end

    def holidays(year)
      { new_year: observed(Date.new(year, 1, 1)), martin_luther_king: nth(3, 1, year, 1), presidents: nth(3, 1, year, 2),
        good_friday: easter(year) - 2, memorial: Date.new(year, 5, 31).then { |day| day - ((day.wday - 1) % 7) },
        juneteenth: observed(Date.new(year, 6, 19)), independence: observed(Date.new(year, 7, 4)), labor: nth(1, 1, year, 9),
        thanksgiving: nth(4, 4, year, 11), christmas: observed(Date.new(year, 12, 25)) }
    end

    it "follow the rule of each holiday" do
      expected = years.flat_map { |year| holidays(year).compact.invert.to_a }.select { |date, _| known.cover?(date) }

      expect(described_class::HOLIDAYS.to_a).to match_array(expected)
    end

    it "end early after Thanksgiving, and on the eve of July 4 and of Christmas" do
      eves = years.flat_map { |year| [Date.new(year, 7, 3), nth(4, 4, year, 11) + 1, Date.new(year, 12, 24)] }
      expected = eves.select { |date| known.cover?(date) && date.on_weekday? && !described_class::HOLIDAYS.key?(date) }

      expect(described_class::EARLY_CLOSES).to match_array(expected)
    end
  end

  describe "the last close of a period, on both exchanges" do
    def last_close?(day, last_day) = ExchangeSession.last_close?(Date.iso8601(day), Date.iso8601(last_day))

    it "is that of the last weekday, or the one before a holiday they share", :aggregate_failures do
      expect(last_close?("2026-12-30", "2026-12-31")).to be(false)
      expect(last_close?("2026-12-31", "2026-12-31")).to be(true)
      expect(last_close?("2027-01-29", "2027-01-31")).to be(true)
      expect(last_close?("2026-12-24", "2026-12-27")).to be(true)
    end

    it "is not known to be over where one of them has a session left, or past the calendar", :aggregate_failures do
      expect(last_close?("2027-05-28", "2027-05-31")).to be(false)
      expect(last_close?("2030-12-24", "2030-12-25")).to be(false)
    end
  end
end
