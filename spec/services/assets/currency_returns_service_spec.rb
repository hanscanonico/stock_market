# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::CurrencyReturnsService do
  let(:today) { Date.new(2026, 12, 20) }
  let(:session) { Date.new(2026, 12, 18) }
  let(:year_end) { Date.new(2025, 12, 31) }

  def asset_with(type, symbol, closes, volume: 1_000_000, **pair)
    create(type, symbol: symbol, currency: "USD", **pair).tap do |asset|
      seed_asset_values(asset, closes.keys) { |date, _i| { close: closes[date], volume: volume } }
      asset.update!(current_price: closes.values.last, current_price_date: closes.keys.last)
    end
  end

  def euro(rates) = asset_with(:foreign_exchange, "EURUSD=X", rates, base_currency: "EUR", quote_currency: "USD")
  def result(currency = "EUR") = described_class.call(currency: currency, today: today)
  def returns(symbol) = result.rows.find { |row| row.symbol == symbol }.returns.compact.transform_values(&:to_h)

  it "turns each close into the currency at the rate of its own day", :aggregate_failures do
    euro({ Date.new(2021, 12, 17) => 1.25, Date.new(2025, 12, 19) => 1.6, year_end => 2.0, session => 1.25 })
    asset_with(:stock, "AAA", { Date.new(2021, 12, 17) => 50.0, Date.new(2025, 12, 19) => 80.0, year_end => 100.0, session => 90.0 })

    expect(returns("AAA")).to eq(year_to_date: { converted: 44.0, dollars: -10.0 }, year: { converted: 44.0, dollars: 12.5 },
                                 five_years: { converted: 80.0, dollars: 80.0 })
    expect(result).to have_attributes(session_date: session, rate: 0.8, dollar_changes: { year_to_date: be_within(0.001).of(60), year: be_within(0.001).of(28), five_years: 0.0 })
    expect(result.rows.sole.price).to eq(72.0)
  end

  it "gives the returns of the instrument page in that currency" do
    euro({ Date.new(2021, 12, 17) => 1.13, Date.new(2025, 12, 19) => 1.17, year_end => 1.18, session => 1.07 })
    stock = asset_with(:stock, "AAA", { Date.new(2021, 12, 17) => 51.0, Date.new(2025, 12, 19) => 83.0, year_end => 97.0, session => 120.0 })
    strip = Assets::ReturnsStripService.call(asset: stock, target_currency: "EUR", today: today)
                                       .to_h { |cell| [cell[:label], cell[:value]&.round(1)] }

    expect(returns("AAA").values.map { |change| change[:converted].round(1) }).to eq(strip.values_at("YTD", "1Y", "5Y"))
  end

  it "takes the rate of the stocks' last session, not a weekend's" do
    euro({ Date.new(2025, 12, 19) => 1.25, Date.new(2025, 12, 20) => 2.0, year_end => 1.0, session => 1.0 })
    asset_with(:stock, "AAA", { Date.new(2025, 12, 19) => 100.0, year_end => 100.0, session => 100.0 })

    expect(returns("AAA")[:year]).to eq(converted: 25.0, dollars: 0.0)
  end

  it "keeps the stocks with the largest traded value of the last three months", :aggregate_failures do
    stub_const("#{described_class}::MOST", 3)
    euro({ year_end => 1.0, session => 1.0 })
    asset_with(:stock, "SMALL", { year_end => 10.0, session => 10.0 }, volume: 1_000)
    asset_with(:stock, "LARGE", { year_end => 10.0, session => 10.0 }, volume: 9_000)
    asset_with(:stock, "COSTLY", { year_end => 500.0, session => 500.0 }, volume: 1_000)
    asset_with(:stock, "ONCE", { Date.new(2026, 9, 17) => 900.0, session => 10.0 }, volume: 1_000)
    asset_with(:stock, "EARLIER", { Date.new(2026, 9, 18) => 50.0, Date.new(2026, 9, 21) => 50.0, session => 10.0 }, volume: 1_000)
    create(:stock, symbol: "PARIS", currency: "EUR", current_price: 900, current_price_date: session)

    expect(result.rows.map(&:symbol)).to eq(%w[COSTLY EARLIER LARGE])
  end

  it "leaves out a period that starts before the stock's history" do
    euro({ Date.new(2021, 12, 17) => 1.0, year_end => 1.0, session => 1.0 })
    asset_with(:stock, "OLD", { Date.new(2021, 12, 17) => 100.0, year_end => 100.0, session => 100.0 })
    asset_with(:stock, "NEW", { year_end => 100.0, session => 110.0 })

    expect(returns("NEW").keys).to eq([:year_to_date])
  end

  it "leaves out a period that starts before the exchange rate's history", :aggregate_failures do
    euro({ year_end => 1.0, session => 1.0 })
    asset_with(:stock, "OLD", { Date.new(2021, 12, 17) => 100.0, year_end => 100.0, session => 100.0 })

    expect(returns("OLD").keys).to eq([:year_to_date])
    expect(result.dollar_changes).to include(five_years: nil)
  end

  it "keeps each currency's figures until the next sync", :aggregate_failures do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    create(:asset_sync_run, :completed, category: "stock", finished_at: 1.day.ago)
    euro({ year_end => 1.0, session => 0.5 })
    asset_with(:foreign_exchange, "USDCAD=X", { year_end => 1.0, session => 3.0 }, base_currency: "USD", quote_currency: "CAD")
    asset_with(:stock, "AAA", { year_end => 100.0, session => 100.0 })

    expect(%w[EUR CAD].map { |currency| result(currency).rate }).to eq([2.0, 3.0])
    Asset.update_all(current_price: 150.0)
    expect(result.rows.sole.price).to eq(200.0)
  end

  it "is empty without an exchange rate, and without a stock", :aggregate_failures do
    expect(result).to have_attributes(session_date: nil, rows: [])

    asset_with(:stock, "AAA", { year_end => 100.0, session => 100.0 })
    expect(result("GBP")).to have_attributes(session_date: session, rate: nil, rows: [])
  end
end
