# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::PerformersService do
  let(:session) { Date.new(2026, 12, 18) }
  let(:today) { Date.new(2026, 12, 20) }

  # A close at the start of each period, then the newest one.
  def stock_with(symbol, year: 100.0, year_to_date: 100.0, month: 100.0, now: 100.0, **attributes)
    closes = { Date.new(2025, 12, 19) => year, Date.new(2025, 12, 31) => year_to_date,
               Date.new(2026, 11, 20) => month, session => now }.compact
    create(:stock, symbol: symbol, **attributes).tap do |stock|
      seed_asset_values(stock, closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
    end
  end

  def period(key, **) = described_class.call(today: today, **).periods.find { |candidate| candidate.key == key }

  def changes(movers) = movers.to_h { |mover| [mover.symbol, mover.change_percent.to_f] }

  it "measures each period from its own first day", :aggregate_failures do
    stock_with("AAA", year: 50.0, year_to_date: 80.0, month: 100.0, now: 120.0)
    stock_with("BBB", year: 200.0, year_to_date: 100.0, month: 80.0, now: 60.0)

    expect(changes(period(:year).best)).to eq("AAA" => 140.0)
    expect(changes(period(:year_to_date).best)).to eq("AAA" => 50.0)
    expect(changes(period(:month).best)).to eq("AAA" => 20.0)
    expect(changes(period(:year).worst)).to eq("BBB" => -70.0)
    expect(changes(period(:year_to_date).worst)).to eq("BBB" => -40.0)
    expect(changes(period(:month).worst)).to eq("BBB" => -25.0)
  end

  it "gives the returns of the instrument page" do
    stock = stock_with("AAA", year: 51.0, year_to_date: 83.0, month: 97.0, now: 120.0)
    strip = Assets::ReturnsStripService.call(asset: stock, today: today).to_h { |cell| [cell[:label], cell[:value]&.round(1)] }

    described_class::PERIODS.each do |key, label|
      expect(period(key).best.first.change_percent.round(1)).to eq(strip.fetch(label))
    end
  end

  it "ranks by size, then by symbol, and leaves the stocks shown at 0.0% out of both lists", :aggregate_failures do
    { "UPB" => 110.0, "UPA" => 110.0, "TOP" => 150.0, "FLAT" => 100.0, "HAIR" => 100.04, "DIP" => 99.96, "LOWB" => 90.0, "LOWA" => 90.0, "END" => 50.0 }
      .each { |symbol, now| stock_with(symbol, now: now) }

    expect(period(:year).best.map(&:symbol)).to eq(%w[TOP UPA UPB])
    expect(period(:year).worst.map(&:symbol)).to eq(%w[END LOWA LOWB])
    expect(period(:year, limit: 2).best.map(&:symbol)).to eq(%w[TOP UPA])
    expect(period(:year, limit: 2).compared).to eq(9)
  end

  it "leaves a stock out of the periods that began before it traded", :aggregate_failures do
    stock_with("NEW", year: nil, year_to_date: nil, month: 50.0)

    expect(changes(period(:month).best)).to eq("NEW" => 100.0)
    expect(period(:year_to_date).compared).to eq(0)
  end

  it "doesn't measure from a close long before the period began" do
    stock = stock_with("GAP", month: nil)
    create(:stock_value, asset: stock, date: Date.new(2026, 11, 9), close: 50.0)

    expect(period(:month).compared).to eq(0)
  end

  it "ranks only the dollar stocks that trade at the shared session for a dollar or more" do
    stock_with("USD", now: 110.0)
    stock_with("PENNY", year: 0.2, now: 0.9)
    stock_with("EUR.PA", now: 150.0, currency: "EUR")
    stock_with("OTHER", now: 105.0)
    seed_asset_values(create(:stock, symbol: "GONE"), [Date.new(2025, 12, 19), Date.new(2026, 8, 24)]) { |_date, i| { close: [10.0, 90.0][i] } }

    expect(period(:year).best.map(&:symbol)).to eq(%w[USD OTHER])
  end

  context "with prices that stopped before a period began" do
    let(:today) { session + 40 }

    it "compares nothing over that period", :aggregate_failures do
      stock_with("AAA", now: 120.0)

      expect(period(:month).compared).to eq(0)
      expect(period(:year_to_date).compared).to eq(1)
    end
  end

  context "with a period that begins on the newest session" do
    let(:today) { session + 30 }

    it "doesn't compare a close with itself" do
      stock_with("AAA", now: 120.0)

      expect(period(:month).compared).to eq(0)
    end
  end

  context "with a new year that has no session yet" do
    let(:session) { Date.new(2026, 12, 31) }
    let(:today) { Date.new(2027, 1, 2) }

    it "keeps ranking the year of the newest session" do
      stock_with("AAA", year_to_date: 80.0, now: 120.0)

      expect(changes(period(:year_to_date).best)).to eq("AAA" => 50.0)
      strip = Assets::ReturnsStripService.call(asset: Asset.find_by_symbol("AAA"), today: today)
      expect(strip.find { |cell| cell[:label] == "YTD" }[:value]).to eq(50.0)
    end
  end

  context "without any price" do
    it "has no session and no period" do
      expect(described_class.call).to have_attributes(session_date: nil, periods: [])
    end
  end

  context "with a real cache store" do
    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
      stock_with("AAA", now: 110.0)
      described_class.call(today: today)
      Assets::Value.where(date: session).update_all(close: 150.0)
      Asset.update_all(current_price: 150.0)
    end

    it "stores nothing while a sync moves the stocks one by one" do
      create(:asset_sync_run, category: "stock", status: "running", total_count: 2, finished_at: nil)
      tomorrow = described_class.call(today: today + 1)
      Asset.update_all(current_price: 200.0)

      expect([tomorrow, described_class.call(today: today + 1)].map { |result| changes(result.periods.last.best) })
        .to eq([{ "AAA" => 50.0 }, { "AAA" => 100.0 }])
    end

    it "keeps the lists until a sync ends or the day changes", :aggregate_failures do
      expect(changes(period(:year).best)).to eq("AAA" => 10.0)
      expect(changes(described_class.call(today: today + 1).periods.last.best)).to eq("AAA" => 50.0)

      create(:asset_sync_run, :completed, category: "stock", finished_at: Time.current)
      expect(changes(period(:year).best)).to eq("AAA" => 50.0)
    end
  end
end
