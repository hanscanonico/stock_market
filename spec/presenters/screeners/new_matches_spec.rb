# frozen_string_literal: true

require "rails_helper"

RSpec.describe Screeners::NewMatches do
  include ActiveSupport::Testing::TimeHelpers

  include_context "with live quotes"

  let(:symbols) { %w[NEAR MID FAR LAST] }

  # 40 closes falling by 1, up by 2.5 every fourth day: an RSI near 45. A fall of 15 brings it below 30.
  before do
    travel_to(Time.utc(2026, 12, 23, 17))
    symbols.each do |symbol|
      stock = create(:stock, symbol: symbol, currency: "USD")
      close = 200.0
      seed_asset_values(stock, Array.new(40) { |i| Date.new(2026, 12, 22) - 39 + i }) { |_date, i| { close: close += (i % 4).zero? ? 2.5 : -1.0 } }
      stock.refresh_price_cache!
    end
  end

  def last_close = Asset.find_by_symbol("NEAR").current_price
  def quote(symbol, fall: 0, **) = publish(live_quote(symbol, price: last_close - fall, previous_close: last_close, **))

  def new_matches
    screen = Screeners::ReadyScreen.find("oversold-stocks")
    described_class.build(criteria: screen.criteria, symbols: symbols) { |rows| screen.sort(rows) }
  end

  it "holds the stocks that match at the current price, the furthest first", :aggregate_failures do
    { "NEAR" => 1, "MID" => 15, "FAR" => 20 }.each { |symbol, fall| quote(symbol, fall: fall) }

    expect(new_matches.rows.map(&:symbol)).to eq(%w[FAR MID])
    expect(new_matches.rows.map(&:value)).to all(be < 30)
    expect(new_matches).to be_started
  end

  context "with two groups of two" do
    before do
      stub_const("#{described_class}::GROUP", 2)
      stub_const("#{described_class}::PROBES", 2)
    end

    it "asks for the first few alone until the session has started", :aggregate_failures do
      expect(new_matches).to have_attributes(stale_symbols: %w[NEAR MID], next_update: 3, rows: [])

      %w[NEAR MID].each { |symbol| quote(symbol, at: 1.day.ago, opens_at: 1.hour.from_now, closes_at: 8.hours.from_now) }
      expect(new_matches).to have_attributes(stale_symbols: [], started?: false, next_update: 300)

      quote("MID")
      expect(new_matches).to have_attributes(stale_symbols: %w[FAR LAST], started?: true)
    end

    it "asks for one group a minute, each every five minutes", :aggregate_failures do
      travel_to(Time.utc(2026, 12, 23, 17, 2, 10))
      symbols.each { |symbol| quote(symbol, opens_at: 2.hours.ago, closes_at: 4.hours.from_now) }

      asked = (1..10).map do |minutes|
        travel_to(Time.utc(2026, 12, 23, 17, 2 + minutes, 10))
        new_matches.stale_symbols.each { |symbol| quote(symbol, opens_at: 2.hours.ago, closes_at: 4.hours.from_now) }
      end
      expect(asked).to eq([[], [], %w[NEAR MID], %w[FAR LAST], [], [], [], %w[NEAR MID], %w[FAR LAST], []])
    end
  end

  it "asks for all of them at once after nobody has for five minutes" do
    symbols.each { |symbol| quote(symbol) }
    travel_to(Time.utc(2026, 12, 23, 17, 7))

    expect(new_matches.stale_symbols).to match_array(symbols)
  end

  it "follows those that match closely", :aggregate_failures do
    travel_to(Time.utc(2026, 12, 23, 17, 1))
    symbols.each { |symbol| quote(symbol, fall: symbol == "MID" ? 15 : 0) }
    expect(new_matches).to have_attributes(stale_symbols: [], next_update: 30)

    travel_to(30.seconds.from_now)
    expect(new_matches.stale_symbols).to eq(%w[MID])
  end

  it "leaves the matches past one request to their group's turn", :aggregate_failures do
    stub_const("#{described_class}::GROUP", 2)
    travel_to(Time.utc(2026, 12, 23, 17, 2, 10))
    symbols.each_with_index { |symbol, i| quote(symbol, fall: 15 + i) }

    travel_to(30.seconds.from_now)
    expect(new_matches.rows.map(&:symbol)).to eq(%w[LAST FAR MID NEAR])
    expect(new_matches.stale_symbols).to eq(%w[LAST FAR])
  end

  it "looks at each market on its own", :aggregate_failures do
    stub_const("#{described_class}::PROBES", 1)
    create(:crypto, symbol: "COIN", currency: "USD", current_price: 100, current_price_date: Date.new(2026, 12, 22))
    both = -> { described_class.build(criteria: Screeners::ReadyScreen.find("oversold-stocks").criteria, symbols: [*symbols, "COIN"]) }
    expect(both.call).to have_attributes(started?: false, stale_symbols: %w[NEAR COIN])

    quote("NEAR", at: 1.day.ago, opens_at: 1.hour.from_now, closes_at: 8.hours.from_now)
    publish(live_quote("COIN", price: 101.0, previous_close: 100.0, zone: "UTC",
                               opens_at: Time.current.beginning_of_day, closes_at: Time.current.end_of_day))
    travel_to(6.minutes.from_now)
    expect(both.call).to be_started
    expect(both.call.stale_symbols).to eq(%w[COIN])
  end

  it "asks for none once the last prices of the session are in", :aggregate_failures do
    session = { at: Time.utc(2026, 12, 23, 18), opens_at: Time.utc(2026, 12, 23, 14, 30), closes_at: Time.utc(2026, 12, 23, 18) }
    travel_to(Time.utc(2026, 12, 23, 18, 31))
    symbols.each { |symbol| quote(symbol, fall: symbol == "MID" ? 15 : 0, **session) }

    travel_to(Time.utc(2026, 12, 23, 18, 55))
    expect(new_matches).to have_attributes(stale_symbols: [], started?: true, next_update: 300)
    expect(new_matches.rows.map(&:symbol)).to eq(%w[MID])
  end

  it "is empty with the feature switched off" do
    Flipper.disable(:live_quotes)

    expect(new_matches).to have_attributes(symbols: [], rows: [], stale_symbols: [], next_update: nil)
  end
end
