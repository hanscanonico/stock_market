# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::GroupPerformersService do
  let(:sessions) { [Date.new(2026, 9, 30), Date.new(2026, 10, 30), Date.new(2026, 11, 30), Date.new(2026, 12, 18)] }

  def stock(symbol, *closes)
    asset = create(:stock, symbol: symbol, name: symbol, currency: "EUR")
    seed_asset_values(asset, sessions.first(closes.size)) { |_date, i| { close: closes[i] } }
    asset
  end

  def call(month = Date.new(2026, 11))
    described_class.call(symbols: %w[UP.PA DOWN.PA MID.PA CHEAP.PA], benchmarks: %w[^FCHI CAC.PA], dates: month.all_month)
  end

  it "ranks every stock of the group over the month, with what each has done since", :aggregate_failures do
    stock("DOWN.PA", 100.0, 100.0, 80.0, 100.0)
    stock("UP.PA", 100.0, 100.0, 125.0, 100.0)
    stock("MID.PA", 100.0, 100.0, 104.0, 104.0)
    stock("OTHER.PA", 100.0, 100.0, 300.0, 300.0)
    seed_asset_values(create(:index, symbol: "^FCHI"), sessions) { |_date, i| { close: [8000.0, 8000.0, 8200.0, 8100.0][i] } }

    expect(call).to have_attributes(first_date: sessions[1], last_date: sessions[2], session_date: sessions[3], risen: 2, median: 4, benchmarks: { "^FCHI" => 2.5, "CAC.PA" => nil })
    expect(call.performers.map { |performer| [performer.symbol, performer.change_percent.to_f, performer.change_since.to_f] })
      .to eq([["UP.PA", 25.0, -20.0], ["MID.PA", 4.0, 0.0], ["DOWN.PA", -20.0, 25.0]])
  end

  it "keeps a stock under one euro" do
    stock("CHEAP.PA", 0.5, 0.5, 0.6, 0.6)

    expect(call.performers.sole.change_percent.round).to eq(20)
  end

  it "leaves out a stock without a price at every session" do
    %w[UP.PA MID.PA].each { |symbol| stock(symbol, 100.0, 100.0, 110.0, 110.0) }
    stock("DOWN.PA", 100.0, 100.0, 90.0, 90.0).asset_values.find_by(date: sessions[1]).destroy

    expect(call.performers.map(&:symbol)).to eq(%w[MID.PA UP.PA])
  end

  it "has no result without prices for the month" do
    stock("UP.PA", 100.0, 100.0, 125.0, 100.0)

    expect(call(Date.new(2025, 3))).to be_nil
  end

  it "keeps the lists of each month and of each group apart", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    stock("UP.PA", 100.0, 110.0, 99.0, 99.0).update!(last_synced_at: 1.day.ago)
    stock("OTHER.PA", 100.0, 100.0, 130.0, 130.0).update!(last_synced_at: 1.day.ago)

    expect([10, 11, 10].map { |month| call(Date.new(2026, month)).median.to_f }).to eq([10.0, -10.0, 10.0])
    other = described_class.call(symbols: %w[OTHER.PA], benchmarks: %w[^FCHI CAC.PA], dates: Date.new(2026, 11).all_month)
    expect(other.median.to_f).to eq(30.0)
  end

  it "keeps a month apart from the quarter and the year that start with it", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    asset = stock("UP.PA", 150.0, 150.0, 150.0, 150.0)
    asset.update!(last_synced_at: 1.day.ago)
    closes = [100.0, 110.0, 120.0, 130.0]
    seed_asset_values(asset, [Date.new(2024, 12, 31), Date.new(2025, 1, 31), Date.new(2025, 3, 31), Date.new(2025, 12, 31)]) { |_date, i| { close: closes[i] } }
    median = ->(dates) { described_class.call(symbols: %w[UP.PA], benchmarks: %w[^FCHI CAC.PA], dates: dates).median.to_f }

    expect([Date.new(2025).all_month, Date.new(2025).all_quarter, Date.new(2025).all_year].map(&median)).to eq([10.0, 20.0, 30.0])
  end

  it "stores nothing while one of the assets was never synced", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    stock("UP.PA", 100.0, 110.0, 99.0).update!(last_synced_at: 2.hours.ago)
    down = stock("DOWN.PA", 100.0, 110.0, 99.0)
    expect(call.performers.size).to eq(2)

    down.asset_values.find_by(date: sessions[2]).update!(close: 88.0)
    expect(call.performers.last.change_percent.to_f).to eq(-20.0)
  end

  it "adds the index fund once its own prices arrive, after those of the stocks", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    stock("UP.PA", 100.0, 110.0, 99.0).update!(last_synced_at: 2.hours.ago)
    fund = create(:etf, symbol: "CAC.PA", currency: "EUR", last_synced_at: 1.day.ago)
    seed_asset_values(fund, sessions.first(2)) { { close: 80.0 } }
    expect(call.benchmarks["CAC.PA"]).to be_nil

    seed_asset_values(fund, [sessions[2]]) { { close: 82.0 } }
    expect(call.benchmarks["CAC.PA"]).to be_nil
    fund.update!(last_synced_at: 1.minute.ago)
    expect(call.benchmarks["CAC.PA"].to_f).to eq(2.5)
  end
end
