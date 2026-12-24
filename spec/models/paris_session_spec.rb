# frozen_string_literal: true

require "rails_helper"

RSpec.describe ParisSession do
  def session_at(text) = described_class.current_or_next(ActiveSupport::TimeZone["Europe/Paris"].parse(text))

  it "runs from 9:00 to 17:30, and to 14:05 on the last days of a year", :aggregate_failures do
    expect(session_at("2026-12-30 17:29").date).to eq(Date.new(2026, 12, 30))
    expect(session_at("2026-12-30 17:30")).to have_attributes(date: Date.new(2026, 12, 31), early_close?: true)
    expect(session_at("2026-12-31 14:05")).to have_attributes(date: Date.new(2027, 1, 4), holiday_name: :new_year)
    expect(session_at("2027-01-04 08:59").opens_at.iso8601).to eq("2027-01-04T09:00:00+01:00")
  end

  it "waits for both holidays of Easter to pass, and names the first" do
    expect(session_at("2027-03-25 18:00")).to have_attributes(date: Date.new(2027, 3, 30), holiday: Date.new(2027, 3, 26), holiday_name: :good_friday)
  end

  it "stays open on New York's own holidays, such as Juneteenth" do
    expect(session_at("2027-06-18 08:00").date).to eq(Date.new(2027, 6, 18))
  end

  it "knows nothing past the published calendar" do
    expect(session_at("2027-12-31 14:05")).to be_nil
  end

  describe "the days entered" do
    let(:known) { Date.new(2026, 12, 24)..described_class::LAST_KNOWN_DAY }

    def on_weekdays(*days)
      (known.begin.year..known.end.year).flat_map { |year| days.map { |month, day| Date.new(year, month, day) } }
                                        .select { |date| date.on_weekday? && known.cover?(date) }
    end

    it "follow the rule of each holiday" do
      good_fridays = NewYorkSession::HOLIDAYS.select { |date, name| name == :good_friday && known.cover?(date) }.keys
      expected = on_weekdays([1, 1], [5, 1], [12, 25], [12, 26]) + good_fridays + good_fridays.map { |friday| friday + 3 }

      expect(described_class::HOLIDAYS.keys).to match_array(expected)
    end

    it "end early on the eves of Christmas and of the new year" do
      expect(described_class::EARLY_CLOSES).to match_array(on_weekdays([12, 24], [12, 31]))
    end
  end
end
