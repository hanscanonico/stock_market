# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::VolatilityService do
  let(:session) { Date.new(2026, 12, 18) }

  # One close a day up to the session, the last given one on that day.
  def stock_with(symbol, closes, last_date: session)
    create(:stock, symbol: symbol).tap do |stock|
      seed_asset_values(stock, (0...closes.size).map { |age| last_date - age }.reverse) { |_date, i| { open: closes[i], close: closes[i] } }
    end
  end

  def rows(*stocks) = described_class.call(assets: stocks, date: session)

  it "gives the yearly rate of the daily changes, the steadiest stock first", :aggregate_failures do
    swinging = stock_with("SWING", [100, 110] * 126)
    steady = stock_with("STEADY", [100, 101] * 126)

    # The daily changes are ±ln(1.10) and ±ln(1.01), and a year has 252 sessions.
    expect(rows(swinging, steady).map(&:symbol)).to eq(%w[STEADY SWING])
    expect(rows(swinging, steady).map { |row| row.volatility.to_f }).to eq([15.8, 151.6])
  end

  it "measures the largest fall from a high to a later low" do
    stock = stock_with("AAA", [20] + ([100] * 120) + [130, 91, 117] + ([110] * 127))

    expect(rows(stock).first.largest_fall.to_f).to eq(-30.0)
  end

  it "looks at the past year only" do
    stock = stock_with("AAA", ([100, 1] * 30) + ([100, 101] * 183))

    expect(rows(stock).first).to have_attributes(volatility: 15.8, largest_fall: -1.0)
  end

  it "leaves out a stock with less than a year of closes, or none at the session" do
    recent = stock_with("NEW", [100, 101] * 120)
    stopped = stock_with("OLD", [100, 101] * 150, last_date: session - 1)

    expect(rows(recent, stopped)).to eq([])
  end

  it "answers nothing for no stock" do
    expect(rows).to eq([])
  end

  context "with a real cache store" do
    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
    end

    def volatility(stock) = rows(stock).first&.volatility

    it "keeps the ranking until a sync ends", :aggregate_failures do
      stock = stock_with("AAA", [100, 101] * 126)
      expect(volatility(stock)).to eq(15.8)
      Assets::Value.where("close > 100").update_all(close: 110)
      expect(volatility(stock)).to eq(15.8)

      create(:asset_sync_run, :completed, category: "stock", finished_at: Time.current)
      expect(volatility(stock)).to eq(151.6)
    end

    it "stores nothing while a sync runs, nor an empty answer", :aggregate_failures do
      stock = stock_with("AAA", [100, 101] * 100)
      expect(volatility(stock)).to be_nil
      seed_asset_values(stock, (200..260).map { |age| session - age }) { |_date, i| { open: 100, close: 100 + (i % 2) } }
      expect(volatility(stock)).to eq(15.8)

      create(:asset_sync_run, category: "stock", status: "running", total_count: 2, finished_at: nil)
      stock_two = stock_with("BBB", [100, 101] * 126)
      rows(stock_two)
      Assets::Value.where("close > 100").update_all(close: 110)
      expect(volatility(stock_two)).to eq(151.6)
    end
  end
end
