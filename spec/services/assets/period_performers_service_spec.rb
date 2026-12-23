# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::PeriodPerformersService do
  let(:first_day) { Date.new(2024, 12, 31) }
  let(:last_day) { Date.new(2025, 12, 31) }
  let(:session) { Date.new(2026, 12, 21) }
  let(:result) { described_class.call(dates: Date.new(2025).all_year) }

  def stock_with(symbol, first: 100.0, last: 100.0, now: 100.0, **attributes)
    closes = { first_day => first, last_day => last, session => now }.compact
    create(:stock, symbol: symbol, **attributes).tap do |stock|
      seed_asset_values(stock, closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
    end
  end

  def changes(performers) = performers.to_h { |performer| [performer.symbol, performer.change_percent.to_f] }

  it "measures the year from its last close to the last close of the year before", :aggregate_failures do
    stock_with("UP", first: 50.0, last: 75.0, now: 60.0)
    stock_with("DOWN", first: 80.0, last: 60.0, now: 90.0)

    expect(result).to have_attributes(first_date: first_day, last_date: last_day, session_date: session)
    expect(changes(result.best)).to eq("UP" => 50.0)
    expect(changes(result.worst)).to eq("DOWN" => -25.0)
    expect((result.best + result.worst).map { |performer| performer.change_since.to_f }).to eq([-20.0, 50.0])
  end

  it "ranks by size, then by symbol, and leaves unchanged stocks out of both lists", :aggregate_failures do
    { "UPB" => 110.0, "UPA" => 110.0, "TOP" => 150.0, "FLAT" => 100.0, "LOWB" => 90.0, "LOWA" => 90.0, "END" => 50.0 }
      .each { |symbol, last| stock_with(symbol, last: last) }

    expect(result.best.map(&:symbol)).to eq(%w[TOP UPA UPB])
    expect(result.worst.map(&:symbol)).to eq(%w[END LOWA LOWB])
    expect(described_class.call(dates: Date.new(2025).all_year, limit: 1).best.map(&:symbol)).to eq(%w[TOP])
  end

  it "counts the stocks that rose and takes the middle return", :aggregate_failures do
    { "A" => 90.0, "B" => 104.0, "C" => 108.0, "D" => 300.0 }.each { |symbol, last| stock_with(symbol, last: last) }

    expect(result).to have_attributes(compared: 4, risen: 3)
    expect(result.median.to_f).to eq(6.0)
  end

  it "rounds the median once, after averaging the two stocks in the middle" do
    { "A" => 108.55, "B" => 108.65 }.each { |symbol, last| stock_with(symbol, last: last) }

    expect(result.median.to_f).to eq(8.6)
  end

  it "compares only the dollar stocks that traded on both days and ended the year at a dollar or more" do
    stock_with("USD", last: 110.0)
    stock_with("EUR.PA", last: 150.0, currency: "EUR")
    stock_with("NEW", first: nil, last: 150.0)
    stock_with("GONE", last: nil)
    stock_with("PENNY", first: 0.1, last: 0.9)

    expect(result).to have_attributes(compared: 1, best: [have_attributes(symbol: "USD")])
  end

  it "leaves out a stock without a price for one of the sessions" do
    whole = stock_with("WHOLE", last: 110.0)
    other = stock_with("OTHER", last: 120.0)
    stock_with("MERGED", last: 36.0)
    [whole, other].each { |stock| seed_asset_values(stock, [Date.new(2025, 7, 15)]) { { close: 105.0 } } }

    expect(result).to have_attributes(compared: 2, worst: be_empty)
  end

  it "measures a month from the last close of the month before to its own" do
    closes = { Date.new(2026, 10, 29) => 10.0, Date.new(2026, 10, 30) => 50.0, Date.new(2026, 11, 2) => 80.0,
               Date.new(2026, 11, 30) => 75.0, Date.new(2026, 12, 1) => 90.0 }
    seed_asset_values(create(:stock, symbol: "AAA"), closes.keys) { |date, _i| { close: closes[date] } }

    expect(described_class.call(dates: Date.new(2026, 11).all_month))
      .to have_attributes(first_date: Date.new(2026, 10, 30), last_date: Date.new(2026, 11, 30), session_date: Date.new(2026, 12, 1),
                          best: [have_attributes(symbol: "AAA", change_percent: 50, change_since: 20)])
  end

  it "says nothing of the time since for a stock that no longer trades" do
    3.times { |i| stock_with("S#{i}", last: 101.0) }
    stock_with("SOLD", last: 200.0, now: nil)

    expect(result.best.first).to have_attributes(symbol: "SOLD", change_since: nil)
  end

  it "says nothing of the time since for a stock that stopped trading during the next year" do
    3.times { |i| stock_with("S#{i}", last: 101.0) }
    sold = stock_with("SOLD", last: 200.0, now: nil)
    seed_asset_values(sold, [Date.new(2026, 6, 15)]) { { close: 250.0 } }

    expect(sold.reload.current_price_date).to eq(Date.new(2026, 6, 15))
    expect(result.best.first).to have_attributes(symbol: "SOLD", change_since: nil)
  end

  it "gives the return of the S&P 500 with dividends over the same days" do
    stock_with("AAA", last: 110.0)
    expect(result.benchmark).to be_nil

    seed_asset_values(create(:index, symbol: "^SP500TR"), [first_day, last_day]) { |_date, i| { close: [200.0, 235.8][i] } }
    expect(described_class.call(dates: Date.new(2025).all_year).benchmark.to_f).to eq(17.9)
  end

  context "with a year whose last session is the newest one" do
    let(:session) { last_day }

    it "has nothing to say of the time since" do
      stock_with("AAA", last: 110.0, now: 110.0)

      expect(result.best.first).to have_attributes(change_percent: 10, change_since: nil)
    end
  end

  it "stores nothing while a stock sync runs, then keeps the lists", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
    run = create(:asset_sync_run, category: "stock")
    symbols = -> { described_class.call(dates: Date.new(2025).all_year).best.map(&:symbol) }

    stock_with("AAA", last: 110.0)
    expect(symbols.call).to eq(%w[AAA])
    stock_with("BBB", last: 120.0)
    expect(symbols.call).to eq(%w[BBB AAA])

    run.update!(status: :completed, finished_at: 1.hour.ago)
    symbols.call
    stock_with("CCC", last: 130.0)
    expect(symbols.call).to eq(%w[BBB AAA])
  end

  it "keeps a month apart from the year that starts with it", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
    seed_asset_values(stock_with("AAA", last: 150.0), [Date.new(2025, 1, 31)]) { { close: 110.0 } }

    expect(described_class.call(dates: Date.new(2025).all_month).median.to_f).to eq(10.0)
    expect(result.median.to_f).to eq(50.0)
  end

  it "keeps the other stocks beside one that has a price on an extra day" do
    { "A" => 110.0, "B" => 120.0, "C" => 130.0 }.each { |symbol, last| stock_with(symbol, last: last) }
    seed_asset_values(Asset.find_by(symbol: "C"), [Date.new(2025, 7, 4)]) { { close: 100.0 } }

    expect(changes(result.best)).to eq("A" => 10.0, "B" => 20.0, "C" => 30.0)
  end

  it "keeps the lists of each period apart" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
    closes = [100.0, 110.0, 99.0]
    seed_asset_values(create(:stock, symbol: "AAA"), [Date.new(2026, 9, 30), Date.new(2026, 10, 30), Date.new(2026, 11, 30)]) { |_date, i| { close: closes[i] } }
    median = ->(month) { described_class.call(dates: month.all_month).median.to_f }

    expect([Date.new(2026, 10), Date.new(2026, 11), Date.new(2026, 10)].map(&median)).to eq([10.0, -10.0, 10.0])
  end

  context "without a price for that year" do
    it "has no result" do
      expect(result).to be_nil
    end
  end

  describe ".months" do
    it "lists the finished months since January 2025", :aggregate_failures do
      expect(described_class.months).to eq([])

      create(:stock, current_price_date: Date.new(2025, 3, 28))
      expect(described_class.months).to eq([Date.new(2025, 1), Date.new(2025, 2)])
    end
  end

  describe ".years" do
    it "opens a year once most stocks have its last session", :aggregate_failures do
      expect(described_class.years).to eq([])

      stocks = Array.new(3) { |i| create(:stock, symbol: "S#{i}", current_price_date: Date.new(2026, 12, 30)) }
      stocks.first.update!(current_price_date: Date.new(2026, 12, 31))
      expect(described_class.years).to eq([2025])

      stocks.second.update!(current_price_date: Date.new(2026, 12, 31))
      expect(described_class.years).to eq([2025, 2026])
    end
  end
end
