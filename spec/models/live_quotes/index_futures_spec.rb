# frozen_string_literal: true

require "rails_helper"

RSpec.describe LiveQuotes::IndexFutures do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:source) { PriceSources::YahooIndexFuturesService }
  let(:futures) { extended_hours(:futures, price: 7458.6, base: 7440.0, at: 10.minutes.ago) }

  before do
    travel_to Time.utc(2026, 12, 24, 13)
    allow(source).to receive(:call).and_return({ "^GSPC" => futures })
  end

  def closed(symbol) = live_quote(symbol, at: 16.hours.ago, opens_at: 90.minutes.from_now, closes_at: 5.hours.from_now)
  def beside(*quotes) = described_class.beside(quotes).map(&:extended)

  it "gives them to an index whose session is over, and to nothing else", :aggregate_failures do
    apple = closed("AAPL").with(extended: extended_hours)

    expect(beside(closed("^GSPC"), apple, closed("^DJI"), closed("^FCHI"))).to eq([futures, extended_hours, nil, nil])
    expect(beside(live_quote("^GSPC"))).to eq([nil])
  end

  it "asks the source once a minute, and only for those indexes", :aggregate_failures do
    beside(closed("AAPL"), live_quote("^GSPC"))
    expect(source).not_to have_received(:call)

    2.times { beside(closed("^GSPC")) }
    expect(source).to have_received(:call).once

    travel 51.seconds
    beside(closed("^GSPC"))
    expect(source).to have_received(:call).twice
  end

  it "counts among the requests of the lists" do
    allow(LiveQuotes::Board).to receive(:request_allowed?).with(list: true).and_return(false)
    beside(closed("^GSPC"))

    expect(source).not_to have_received(:call)
  end

  it "leaves the quotes as they are if the source fails" do
    allow(source).to receive(:call).and_raise(PriceSources::FetchError)

    expect(described_class.beside([closed("^GSPC")])).to eq([closed("^GSPC")])
  end

  # The third Friday is December 18.
  { "2026-12-09" => true, "2026-12-10" => false, "2026-12-14" => false, "2026-12-15" => true, "2026-11-16" => true }.each do |day, shown|
    it "#{shown ? 'gives' : 'leaves out'} them on #{day}, by the change of contract" do
      travel_to Time.utc(*day.split("-"), 13)

      expect(beside(closed("^GSPC")).any?).to be(shown)
    end
  end

  { "Friday 21:59" => [2027, 1, 8, 21, 59], "Sunday 23:00" => [2027, 1, 10, 23] }.each do |moment, time|
    it "asks for them on #{moment}, UTC" do
      travel_to Time.utc(*time)

      expect(beside(closed("^GSPC"))).to eq([futures])
    end
  end

  { "Friday 22:00" => [2027, 1, 8, 22], "Saturday" => [2027, 1, 9, 12], "Sunday 22:59" => [2027, 1, 10, 22, 59] }.each do |moment, time|
    it "asks for nothing on #{moment}, UTC, as they don't trade", :aggregate_failures do
      travel_to Time.utc(*time)

      expect(beside(closed("^GSPC"))).to eq([nil])
      expect(source).not_to have_received(:call)
    end
  end

  it "counts the days before the change of contract in New York" do
    travel_to Time.utc(2026, 12, 10, 2)

    expect(beside(closed("^GSPC"))).to eq([futures])
  end
end
