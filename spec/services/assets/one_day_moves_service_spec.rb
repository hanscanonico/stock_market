# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::OneDayMovesService do
  subject(:result) { described_class.call(dates: Date.new(2026).all_year) }

  let(:sessions) { [Date.new(2025, 12, 30), Date.new(2025, 12, 31), Date.new(2026, 1, 2), Date.new(2026, 1, 5), Date.new(2026, 1, 6), Date.new(2026, 1, 7)] }

  def stock_closing(symbol, *closes, volume: 1_000_000, dates: sessions, currency: "USD")
    stock = create(:stock, symbol: symbol, name: "#{symbol} Corp.", currency: currency)
    seed_asset_values(stock, dates) { |_date, i| { close: closes[i], volume: volume } }
  end

  def moves(list) = list.map { |move| [move.symbol, move.date.iso8601, move.change_percent, move.change_since] }

  before do
    stock_closing("KO", 60.0, 60.0, 60.0, 60.0, 60.0, 60.0)
    stock_closing("PG", 100.0, 100.0, 100.0, 100.0, 100.0, 100.0)
  end

  it "ranks the falls and the rises from one close to the next, with what each stock did since" do
    stock_closing("AAA", 100.0, 100.0, 70.0, 70.0, 84.0, 105.0)
    stock_closing("BBB", 50.0, 50.0, 50.0, 40.0, 40.0, 60.0)

    expect(moves(result.falls)).to eq([["AAA", "2026-01-02", -30.0, 50.0], ["BBB", "2026-01-05", -20.0, 50.0]])
    expect(moves(result.rises)).to eq([["BBB", "2026-01-07", 50.0, nil], ["AAA", "2026-01-07", 25.0, nil], ["AAA", "2026-01-06", 20.0, 25.0]])
    expect(result).to have_attributes(session_date: Date.new(2026, 1, 7), compared: 4, large_falls: 2, large_rises: 3)
  end

  it "keeps the moves of 10% or more, and counts those of 20% or more" do
    stock_closing("AAA", 100.0, 100.0, 90.0, 81.9, 98.3, 98.3)

    expect(moves(result.falls)).to eq([["AAA", "2026-01-02", -10.0, 9.2]])
    expect(result).to have_attributes(large_falls: 0, large_rises: 1)
  end

  it "leaves out the moves and the stocks of other years", :aggregate_failures do
    stock_closing("AAA", 100.0, 50.0, 50.0, 50.0, 50.0, 50.0)
    stock_closing("OLD", 10.0, 10.0, dates: sessions.first(2))
    before = described_class.call(dates: Date.new(2025).all_year)

    expect(result).to have_attributes(falls: [], compared: 3)
    expect(moves(before.falls)).to eq([["AAA", "2025-12-31", -50.0, 0.0]])
    expect(before.compared).to eq(4)
  end

  it "leaves out a stock that missed the session before" do
    stock_closing("AAA", 100.0, 100.0, 50.0, 25.0, 25.0, dates: [sessions[0], sessions[1], sessions[3], sessions[4], sessions[5]])

    expect(moves(result.falls)).to eq([["AAA", "2026-01-06", -50.0, 0.0]])
  end

  it "leaves out a price made on little trading, on that day or on the day before", :aggregate_failures do
    stock_closing("AAA", 100.0, 100.0, 50.0, 50.0, 50.0, 50.0, volume: 150_000)
    listing = create(:stock, symbol: "BBB", currency: "USD")
    seed_asset_values(listing, sessions.last(3)) { |_date, i| [{ close: 200.0, volume: 400 }, { close: 270.0, volume: 900_000 }, { close: 350.0, volume: 900_000 }][i] }

    expect(result.falls).to be_empty
    expect(moves(result.rises)).to eq([["BBB", "2026-01-07", 29.6, nil]])
  end

  it "keeps a move made on exactly ten million dollars" do
    stock_closing("AAA", 100.0, 100.0, 80.0, 80.0, 80.0, 80.0, volume: 125_000)

    expect(moves(result.falls)).to eq([["AAA", "2026-01-02", -20.0, 0.0]])
  end

  it "follows US stocks only, and stops at the session that most of them share", :aggregate_failures do
    stock_closing("OR.PA", 400.0, 400.0, 200.0, 200.0, 200.0, 200.0, currency: "EUR")
    stock_closing("AAA", 100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 50.0, dates: [*sessions, Date.new(2026, 1, 8)])

    expect(result).to have_attributes(session_date: Date.new(2026, 1, 7), falls: [], compared: 3)
  end

  it "keeps the other stocks beside one that has a price on a day without a session" do
    stock_closing("AAA", 100.0, 100.0, 100.0, 70.0, 70.0, 70.0)
    seed_asset_values(Asset.find_by_symbol("KO"), [Date.new(2026, 1, 3)]) { { close: 60.0 } }

    expect(moves(result.falls)).to eq([["AAA", "2026-01-05", -30.0, 0.0]])
  end

  it "puts up with a price rounded to zero" do
    stock_closing("AAA", 0.1, 0.0, 0.1, 0.0, 0.1, 0.1)

    expect(result).to have_attributes(falls: [], rises: [])
  end

  it "keeps the moves of each year apart", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
    stock_closing("AAA", 100.0, 80.0, 60.0, 60.0, 60.0, 60.0)
    falls = ->(year) { described_class.call(dates: Date.new(year).all_year).falls.map(&:change_percent) }

    expect([2025, 2026, 2025].map(&falls)).to eq([[-20.0], [-25.0], [-20.0]])
  end

  it "shows no later change for a stock that has stopped trading" do
    stock_closing("AAA", 100.0, 100.0, 70.0, dates: sessions.first(3))

    expect(moves(result.falls)).to eq([["AAA", "2026-01-02", -30.0, nil]])
  end

  it "lists as many moves as asked" do
    stock_closing("AAA", 100.0, 100.0, 70.0, 49.0, 30.0, 20.0)

    expect(moves(described_class.call(dates: Date.new(2026).all_year, limit: 2).falls).map(&:second)).to eq(%w[2026-01-06 2026-01-07])
  end

  context "without any price" do
    before { Assets::Value.delete_all }

    it "has nothing to say" do
      Asset.update_all(current_price_date: nil)

      expect(described_class.call(dates: Date.new(2026).all_year)).to be_nil
    end
  end
end
