# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketDates::CalendarFileService do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to(Time.utc(2026, 12, 23, 9)) }

  def file(locale = :en) = described_class.call(locale: locale)

  # The fields of each event, with the folded lines joined again.
  def events(text)
    text.gsub("\r\n ", "").split("BEGIN:VEVENT\r\n").drop(1).map do |event|
      event.lines(chomp: true).take_while { |line| line != "END:VEVENT" }.to_h { |line| line.split(":", 2) }
    end
  end

  it "keeps the dates since last January and gives each event its hour, text and page", :aggregate_failures do
    first = events(file).first
    decision = events(file).find { |event| event["UID"].start_with?("fed-2027-01-27") }
    expiry = events(file).find { |event| event["UID"].start_with?("expiry-2027-03-19") }

    expect(first["DTSTART"]).to eq("20250129T190000Z")
    expect(first["DURATION"]).to eq("PT30M")
    expect(decision).to eq("UID" => "fed-2027-01-27@vantage-ledger.com", "DTSTAMP" => "20261223T000000Z",
                           "DTSTART" => "20270127T190000Z", "DURATION" => "PT30M", "SUMMARY" => "Fed decision",
                           "DESCRIPTION" => "What happened on the past ones: https://vantage-ledger.com/fed-decision-days",
                           "URL" => "https://vantage-ledger.com/fed-decision-days", "TRANSP" => "TRANSPARENT")
    expect(expiry).to include("DTSTART;VALUE=DATE" => "20270319", "SUMMARY" => "Triple witching")
  end

  it "adds the closing days of both exchanges as whole-day events, leaving the others as they were", :aggregate_failures do
    closed, others = events(file).partition { |event| event["UID"].start_with?("closed-") }
    dates = MarketCalendar.since(Date.new(2025, 1, 1)).map { |event| "#{event.kind}-#{event.date.iso8601}@vantage-ledger.com" }

    expect(closed.find { |event| event["UID"] == "closed-new-york-2027-01-18@vantage-ledger.com" }).to eq(
      "UID" => "closed-new-york-2027-01-18@vantage-ledger.com", "DTSTAMP" => "20261223T000000Z",
      "DTSTART;VALUE=DATE" => "20270118", "SUMMARY" => "New York closed: Martin Luther King Jr. Day",
      "DESCRIPTION" => "Every closing day of this year and the next\\, and the S&P 500 around the past ones: " \
                       "https://vantage-ledger.com/stock-market-holidays",
      "URL" => "https://vantage-ledger.com/stock-market-holidays", "TRANSP" => "TRANSPARENT"
    )
    expect(closed.pluck("UID")).to include("closed-new-york-2026-12-25@vantage-ledger.com",
                                           "closed-paris-2027-03-29@vantage-ledger.com")
    expect(closed.size).to eq(NewYorkSession::HOLIDAYS.size + ParisSession::HOLIDAYS.size)
    expect(others.pluck("UID")).to eq(dates)
    expect(file(:fr)).to include("SUMMARY:Bourse de Paris fermée\u00a0: Lundi de Pâques\r\n")
  end

  it "follows the format: one calendar, lines of 75 bytes, escaped commas, no identifier twice", :aggregate_failures do
    text = file(:fr)

    expect(text).to start_with("BEGIN:VCALENDAR\r\nVERSION:2.0\r\n").and end_with("END:VEVENT\r\nEND:VCALENDAR\r\n")
    expect(text).to include("X-WR-CALNAME:Calendrier boursier (VantageLedger)\r\n")
    expect(text.scan(/(?<!\r)\n/)).to be_empty
    expect(text.split("\r\n").map(&:bytesize).max).to eq(75)
    expect(text).to include("SUMMARY:Quatre sorcières\\, New York\r\n")
    expect(events(text).pluck("UID").tally.values.uniq).to eq([1])
    expect(events(text).pluck("URL")).to all(start_with("https://vantage-ledger.com/fr/"))
  end

  it "counts an accent as two bytes" do
    allow(I18n).to receive(:t).and_return("é" * 100)

    expect(file.split("\r\n").map(&:bytesize).max).to be <= 75
  end
end
