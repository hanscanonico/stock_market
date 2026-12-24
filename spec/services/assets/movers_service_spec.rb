# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::MoversService do
  let(:session) { Date.new(2026, 12, 18) }

  def stock_with(symbol, closes, last_date: session, **attributes)
    dates = closes.each_index.map { |i| last_date - (closes.size - 1 - i) }
    create(:stock, symbol: symbol, **attributes).tap do |stock|
      seed_asset_values(stock, dates) { |_date, i| { open: 1.0, close: closes[i] } }
    end
  end

  # One close a year ago, then the given ones up to the session.
  def year_old_stock(symbol, year_ago, *closes)
    stock_with(symbol, closes).tap { |stock| create(:stock_value, asset: stock, date: session - 360, close: year_ago) }
  end

  def symbols(key, **)
    described_class.call(**).rankings.fetch(key).movers.map(&:symbol)
  end

  it "ranks gains and losses by their size, leaving unchanged stocks out" do
    stock_with("UP2", [100.0, 102.0])
    stock_with("UP9", [100.0, 109.0])
    stock_with("FLAT", [100.0, 100.0])
    stock_with("DOWN1", [100.0, 99.0])
    stock_with("DOWN8", [100.0, 92.0])

    aggregate_failures do
      expect(symbols(:gainers)).to eq(%w[UP9 UP2])
      expect(symbols(:losers)).to eq(%w[DOWN8 DOWN1])
    end
  end

  it "keeps the first stocks of a long list and still counts them all" do
    stock_with("UP1", [100.0, 101.0])
    stock_with("UP2", [100.0, 102.0])
    stock_with("UP3", [100.0, 103.0])

    aggregate_failures do
      expect(symbols(:gainers, limit: 2)).to eq(%w[UP3 UP2])
      expect(described_class.call(limit: 2).rankings[:gainers].total).to eq(3)
    end
  end

  it "ranks only dollar stocks worth a dollar or more" do
    stock_with("USD", [100.0, 101.0])
    stock_with("PENNY", [0.5, 0.9])
    stock_with("EUR.PA", [100.0, 150.0], currency: "EUR")
    seed_asset_values(create(:crypto, symbol: "BTC"), [session - 1, session]) { |_date, i| { close: [100.0, 150.0][i] } }

    expect(symbols(:gainers)).to eq(%w[USD])
  end

  it "orders stocks with the same change by symbol" do
    %w[CCC AAA BBB].each { |symbol| stock_with(symbol, [100.0, 101.0]) }
    %w[ZZZ XXX YYY].each { |symbol| stock_with(symbol, [100.0, 99.0]) }

    aggregate_failures do
      expect(symbols(:gainers, limit: 2)).to eq(%w[AAA BBB])
      expect(symbols(:losers, limit: 2)).to eq(%w[XXX YYY])
    end
  end

  context "with a real cache store" do
    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      stock_with("AAA", [100.0, 101.0])
      stock_with("BBB", [100.0, 102.0])
      create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
      described_class.call
      Asset.where(symbol: %w[AAA BBB]).find_each do |stock|
        create(:stock_value, asset: stock, date: session + 3, close: stock.symbol == "AAA" ? 111.1 : 102.0)
      end
    end

    it "keeps the last complete lists while a sync is running", :aggregate_failures do
      create(:asset_sync_run, category: "stock")

      expect(described_class.call.session_date).to eq(session)
      expect(described_class.call.rankings[:gainers].movers.map(&:to_h)).to match(
        [a_hash_including(symbol: "BBB", price: 102, change_percent: 2),
         a_hash_including(symbol: "AAA", price: 101, change_percent: 1)]
      )
    end

    it "moves to the new session once the sync has finished", :aggregate_failures do
      create(:asset_sync_run, :completed, category: "stock")

      expect(described_class.call.session_date).to eq(session + 3)
      expect(symbols(:gainers)).to eq(%w[AAA])
    end

    it "ignores another category's sync" do
      create(:asset_sync_run, :completed, category: "crypto")

      expect(described_class.call.session_date).to eq(session)
    end
  end

  it "keeps the session most stocks share, whatever a few others are priced on" do
    stock_with("AAA", [100.0, 101.0])
    stock_with("BBB", [100.0, 102.0])
    stock_with("STALE", [100.0, 150.0], last_date: session - 10)
    stock_with("EARLY", [100.0, 150.0], last_date: session + 3)

    aggregate_failures do
      expect(described_class.call.session_date).to eq(session)
      expect(symbols(:gainers)).to eq(%w[BBB AAA])
    end
  end

  context "with a stock that has no price on the session before" do
    before do
      stock_with("AAA", [100.0, 101.0, 102.0])
      stock_with("BBB", [100.0, 101.0, 100.0])
      stock_with("FLAT", [100.0, 100.0, 100.0])
    end

    # Its change covers two sessions, and can hide a split.
    def stock_missing_a_session(symbol, close)
      stock_with(symbol, [100.0], last_date: session - 2).tap do |stock|
        create(:stock_value, asset: stock, date: session - 360, close: 100.0)
        create(:stock_value, asset: stock, date: session, close: close)
      end
    end

    it "leaves it out of every list", :aggregate_failures do
      stock_missing_a_session("RISEN", 150.0)
      stock_missing_a_session("FALLEN", 50.0)

      expect(symbols(:gainers)).to eq(%w[AAA])
      expect(symbols(:losers)).to eq(%w[BBB])
      expect(symbols(:highs) + symbols(:lows)).to be_empty
      expect(described_class.call.rankings[:gainers].total).to eq(1)
    end
  end

  it "takes the session before from most stocks, whatever another stock or other assets were priced on" do
    %w[AAA BBB].each do |symbol|
      stock = stock_with(symbol, [100.0], last_date: session - 3)
      create(:stock_value, asset: stock, date: session, close: 101.0)
    end
    stock_with("STRAY", [100.0, 150.0])
    create_list(:crypto, 3).each { |crypto| create(:stock_value, asset: crypto, date: session - 1) }

    expect(symbols(:gainers)).to eq(%w[AAA BBB])
  end

  it "finds the session before a long closure" do
    stock_with("AAA", [100.0], last_date: session - 5).tap { |stock| create(:stock_value, asset: stock, date: session, close: 101.0) }

    expect(symbols(:gainers)).to eq(%w[AAA])
  end

  it "lists closes above or below every other close of the past year" do
    year_old_stock("HIGH", 90.0, 100.0, 101.0)
    year_old_stock("TIED", 101.0, 100.0, 101.0)
    year_old_stock("LOW", 110.0, 100.0, 99.0)
    year_old_stock("BETWEEN", 90.0, 100.0, 99.0)

    aggregate_failures do
      expect(symbols(:highs)).to eq(%w[HIGH])
      expect(symbols(:lows)).to eq(%w[LOW])
    end
  end

  it "keeps the largest moves among the new highs and lows" do
    year_old_stock("HIGH1", 90.0, 100.0, 101.0)
    year_old_stock("HIGH3", 90.0, 100.0, 103.0)
    year_old_stock("LOW1", 110.0, 100.0, 99.0)
    year_old_stock("LOW3", 110.0, 100.0, 97.0)

    aggregate_failures do
      expect(symbols(:highs, limit: 1)).to eq(%w[HIGH3])
      expect(symbols(:lows, limit: 1)).to eq(%w[LOW3])
    end
  end

  it "ignores a higher close from more than a year ago" do
    stock = year_old_stock("HIGH", 90.0, 100.0, 101.0)
    create(:stock_value, asset: stock, date: session - 366, close: 500.0)

    expect(symbols(:highs)).to eq(%w[HIGH])
  end

  it "waits for a year of closes before calling a high" do
    stock_with("NEW", [100.0, 101.0])

    aggregate_failures do
      expect(symbols(:gainers)).to eq(%w[NEW])
      expect(symbols(:highs)).to be_empty
    end
  end

  it "has no session without a priced stock" do
    create(:stock, symbol: "EMPTY")

    expect(described_class.call).to have_attributes(session_date: nil, rankings: {})
  end

  it_behaves_like "a list left uncached during a stock sync"
end
