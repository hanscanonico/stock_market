# frozen_string_literal: true

require "rails_helper"

RSpec.describe Markets::PeriodService do
  include ActiveSupport::Testing::TimeHelpers

  subject(:groups) { described_class.call(dates: Date.new(2026).all_year).index_by(&:key) }

  before { travel_to(Time.utc(2026, 12, 22, 9)) }

  def seed(factory, symbol, closes)
    asset = create(factory, symbol: symbol)
    seed_asset_values(asset, closes.keys.map(&:to_date)) { |_date, i| { close: closes.values[i] } }
    asset
  end

  def changes(key)
    groups.fetch(key).rows.map { |row| [row.symbol, row.change.round(2)] }
  end

  it "measures each asset between the last closes of two years, best first", :aggregate_failures do
    seed(:index, "^GSPC", "2025-12-30" => 90.0, "2025-12-31" => 100.0, "2026-12-21" => 107.5)
    seed(:index, "^DJI", "2025-12-31" => 200.0, "2026-06-30" => 300.0, "2026-12-21" => 220.0)

    expect(changes(:us_stocks)).to eq([["^DJI", 10.0], ["^GSPC", 7.5]])
    expect(groups[:us_stocks].dates).to eq(first: Date.new(2025, 12, 31), last: Date.new(2026, 12, 21))
  end

  it "gives yields in points, from the shortest to the longest", :aggregate_failures do
    seed(:interest_rate, "^TNX", "2025-12-31" => 4.16, "2026-12-21" => 5.01)
    seed(:interest_rate, "^IRX", "2025-12-31" => 3.79, "2026-12-21" => 3.55)

    expect(changes(:yields)).to eq([["^IRX", -0.24], ["^TNX", 0.85]])
  end

  it "stops at the last close of a finished year" do
    seed(:commodity, "GC=F", "2024-12-31" => 100.0, "2025-12-31" => 164.37, "2026-01-02" => 170.0)

    expect(described_class.call(dates: Date.new(2025).all_year).sole.rows.sole).to have_attributes(change: be_within(0.001).of(64.37), close: 164.37)
  end

  it "starts a month that follows a long weekend from the close before it" do
    seed(:index, "^GSPC", "2024-03-28" => 100.0, "2024-04-01" => 99.0, "2024-04-30" => 96.0)

    month = described_class.call(dates: Date.new(2024, 4).all_month).sole
    expect(month).to have_attributes(first_date: Date.new(2024, 3, 28), rows: [have_attributes(change: be_within(0.001).of(-4))])
  end

  it "leaves out what has no close at either end of the year", :aggregate_failures do
    seed(:crypto, "BTC-USD", "2025-12-31" => 100.0, "2026-12-20" => 53.0)
    seed(:crypto, "ETH-USD", "2026-01-05" => 100.0, "2026-12-20" => 53.0)
    seed(:commodity, "SI=F", "2025-12-31" => 100.0, "2026-11-30" => 90.0)

    expect(changes(:crypto)).to eq([["BTC-USD", -47.0]])
    expect(groups).not_to have_key(:commodities)
  end

  it "keeps at its last close what has not traded yet in a year that just began" do
    travel_to(Time.utc(2027, 1, 5, 4))
    seed(:etf, "XLE", "2026-12-31" => 100.0, "2027-01-04" => 102.0)
    seed(:etf, "XLK", "2026-12-31" => 100.0)
    seed(:commodity, "GC=F", "2026-12-31" => 100.0)

    changes = described_class.call(dates: Date.new(2027).all_year).to_h { |group| [group.key, group.rows.to_h { |row| [row.symbol, row.change.round(2)] }] }

    expect(changes).to eq(commodities: { "GC=F" => 0.0 }, sectors: { "XLE" => 2.0, "XLK" => 0.0 })
  end

  it "leaves out of a past day what did not trade on it" do
    seed(:etf, "XLE", "2026-12-18" => 100.0, "2026-12-21" => 102.0)
    seed(:etf, "XLK", "2026-12-18" => 100.0)
    day = Date.new(2026, 12, 21)

    expect(described_class.call(dates: day..day).sole.rows.map(&:symbol)).to eq(["XLE"])
  end

  it "leaves out what starts from another day than the rest of its group" do
    seed(:etf, "XLE", "2025-12-31" => 100.0, "2026-12-21" => 139.0)
    seed(:etf, "XLK", "2025-12-31" => 100.0, "2026-12-21" => 118.0)
    seed(:etf, "XLV", "2025-12-29" => 100.0, "2026-12-21" => 117.0)

    expect(changes(:sectors)).to eq([["XLE", 39.0], ["XLK", 18.0]])
  end

  it "ignores the lone weekend quotes of a currency", :aggregate_failures do
    travel_to(Time.utc(2027, 3, 2, 9))
    seed(:foreign_exchange, "EURUSD=X", "2027-01-29" => 1.10, "2027-02-26" => 1.21)
    seed(:foreign_exchange, "GBPUSD=X", "2027-01-29" => 1.20, "2027-01-30" => 1.30, "2027-02-26" => 1.26, "2027-02-27" => 1.40)
    seed(:foreign_exchange, "USDJPY=X", "2027-01-29" => 150.0, "2027-01-31" => 160.0, "2027-02-26" => 153.0, "2027-02-28" => 170.0)
    currencies = described_class.call(dates: Date.new(2027, 2).all_month).sole

    expect(currencies.rows.map { |row| [row.symbol, row.change.round(2)] }).to eq([["EURUSD=X", 10.0], ["GBPUSD=X", 5.0], ["USDJPY=X", 2.0]])
    expect(currencies.dates).to eq(first: Date.new(2027, 1, 29), last: Date.new(2027, 2, 26))
  end

  it "names every asset it lists in both languages, and lists only assets we follow", :aggregate_failures do
    symbols = described_class::GROUPS.values.flatten

    %i[en fr].each { |locale| expect(I18n.t("markets.names", locale: locale).keys.map(&:to_s)).to match_array(symbols) }
    expect(symbols - Asset.all_defined_symbols.pluck(:symbol)).to be_empty
  end

  it "measures a month from the last close of the month before to its own" do
    seed(:index, "^GSPC", "2026-10-29" => 90.0, "2026-10-30" => 100.0, "2026-11-01" => 80.0, "2026-11-16" => 120.0, "2026-11-30" => 96.9, "2026-12-01" => 99.0)

    expect(described_class.call(dates: Date.new(2026, 11).all_month).sole)
      .to have_attributes(dates: { first: Date.new(2026, 10, 30), last: Date.new(2026, 11, 30) },
                          rows: [have_attributes(close: 96.9, change: be_within(0.001).of(-3.1))])
  end

  it "keeps the figures of each period apart" do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    seed(:index, "^GSPC", "2026-09-30" => 100.0, "2026-10-30" => 110.0, "2026-11-30" => 99.0).update!(last_synced_at: 1.hour.ago)
    change = ->(dates) { described_class.call(dates: dates).sole.rows.sole.change.round(1) }

    expect([Date.new(2026, 10), Date.new(2026, 11), Date.new(2026, 10)].map { |month| change.call(month.all_month) }).to eq([10.0, -10.0, 10.0])
  end

  it "keeps the figures of January apart from those of its year", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    seed(:index, "^GSPC", "2024-12-31" => 100.0, "2025-01-31" => 104.0, "2025-12-31" => 120.0).update!(last_synced_at: 1.hour.ago)

    expect(described_class.call(dates: Date.new(2025).all_month).sole.rows.sole.close).to eq(104.0)
    expect(described_class.call(dates: Date.new(2025).all_year).sole.rows.sole.close).to eq(120.0)
  end

  describe ".months" do
    it "lists the months since January 2019, up to the one under way", :aggregate_failures do
      expect(described_class.months).to eq([])

      create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2019, 3, 28))
      expect(described_class.months).to eq([Date.new(2019, 1), Date.new(2019, 2), Date.new(2019, 3)])
      expect(described_class.quarters).to eq([Date.new(2019, 1)])
    end
  end

  describe ".finished?" do
    def finished?(month) = described_class.finished?(month.all_month)

    it "waits for the closes of the last session", :aggregate_failures do
      expect(finished?(Date.new(2019, 2))).to be_falsey

      stock = create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2019, 3, 28))
      expect([Date.new(2019, 2), Date.new(2019, 3)].map { finished?(it) }).to eq([true, false])
      expect(described_class.finished?(Date.new(2019, 1).all_quarter)).to be(false)

      stock.update!(current_price_date: Date.new(2019, 3, 29))
      expect(finished?(Date.new(2019, 3))).to be(true)
      expect(described_class.finished?(Date.new(2019, 1).all_quarter)).to be(true)
    end
  end

  describe ".years" do
    it "is empty without prices" do
      expect(described_class.years).to eq([])
    end

    it "runs up to the year of the newest session" do
      create(:stock, symbol: "KO", current_price: 80, current_price_date: Date.new(2026, 12, 21))

      expect(described_class.years).to eq((2019..2026).to_a)
    end
  end
end
