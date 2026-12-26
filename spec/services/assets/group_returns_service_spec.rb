# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::GroupReturnsService do
  let(:today) { Date.new(2026, 12, 20) }
  let(:session) { Date.new(2026, 12, 18) }

  def stock_with(symbol, closes)
    create(:stock, symbol: symbol, name: "#{symbol} SA", currency: "EUR").tap do |stock|
      seed_asset_values(stock, closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
      stock.update!(current_price: closes.values.last, current_price_date: closes.keys.last)
    end
  end

  def result(*symbols, **) = described_class.call(symbols: symbols, today: today, **)
  def returns(symbol, *others) = result(symbol, *others).rows.find { |row| row.symbol == symbol }.returns

  it "measures each period from its own first day" do
    stock_with("AAA.PA", Date.new(2016, 12, 20) => 25.0, Date.new(2021, 12, 17) => 50.0, Date.new(2025, 12, 19) => 80.0,
                         Date.new(2025, 12, 31) => 100.0, session => 150.0)

    expect(returns("AAA.PA")).to eq(year_to_date: 50.0, year: 87.5, five_years: 200.0, ten_years: 500.0)
  end

  it "works out the periods asked for only, all in one query", :aggregate_failures do
    stock_with("AAA.PA", Date.new(2021, 12, 17) => 50.0, Date.new(2025, 12, 19) => 80.0, session => 150.0)

    expect(result("AAA.PA", periods: [:year]).rows.sole.returns).to eq(year: 87.5)
    expect(count_queries { result("AAA.PA", periods: [:year]) }).to eq(count_queries { result("AAA.PA") })
  end

  it "gives the returns of the instrument page" do
    stock = stock_with("AAA.PA", Date.new(2021, 12, 17) => 51.0, Date.new(2025, 12, 19) => 83.0, Date.new(2025, 12, 31) => 97.0, session => 120.0)
    strip = Assets::ReturnsStripService.call(asset: stock, today: today).to_h { |cell| [cell[:label], cell[:value]&.round(1)] }

    expect(returns("AAA.PA").values_at(:year_to_date, :year, :five_years).map { |change| change.round(1) }).to eq(strip.values_at("YTD", "1Y", "5Y"))
  end

  it "leaves out a period that starts before the stock's history" do
    stock_with("NEW.PA", Date.new(2025, 12, 19) => 100.0, Date.new(2025, 12, 31) => 100.0, session => 110.0)

    expect(returns("NEW.PA")).to include(year: 10.0, five_years: nil, ten_years: nil)
  end

  it "stops every stock at the newest session they all have", :aggregate_failures do
    stock_with("AAA.PA", Date.new(2025, 12, 31) => 100.0, Date.new(2026, 12, 17) => 120.0)
    stock_with("BBB.PA", Date.new(2025, 12, 31) => 100.0, Date.new(2026, 12, 17) => 130.0, session => 190.0)

    expect(result("AAA.PA", "BBB.PA").session_date).to eq(Date.new(2026, 12, 17))
    expect(returns("BBB.PA", "AAA.PA")).to include(year_to_date: 30.0)
  end

  it "leaves out a stock whose prices have stopped" do
    stock_with("AAA.PA", Date.new(2025, 12, 31) => 100.0, session => 120.0)
    stock_with("OLD.PA", Date.new(2025, 12, 31) => 100.0, Date.new(2026, 12, 4) => 130.0)

    expect(result("AAA.PA", "OLD.PA").rows.map(&:symbol)).to eq(["AAA.PA"])
  end

  context "with a newest session still in the previous year" do
    let(:today) { Date.new(2027, 1, 2) }

    it "keeps that year's return until the new one has a session" do
      stock_with("AAA.PA", Date.new(2025, 12, 31) => 100.0, Date.new(2026, 12, 31) => 125.0)

      expect(returns("AAA.PA")).to include(year_to_date: 25.0)
    end
  end

  it "keeps the exact figure, so that a page rounds it once" do
    stock_with("AAA.PA", Date.new(2016, 12, 20) => 100_000.0, session => 308_497.0)

    expect(returns("AAA.PA")[:ten_years].to_f).to be_within(0.0001).of(208.497)
  end

  it "leaves out a stock back from a suspension that the newest common session falls into" do
    stock_with("AAA.PA", Date.new(2025, 12, 31) => 100.0, Date.new(2026, 12, 17) => 120.0)
    stock_with("BACK.PA", Date.new(2025, 12, 31) => 100.0, Date.new(2026, 11, 20) => 90.0, session => 95.0)

    expect(result("AAA.PA", "BACK.PA").rows.map(&:symbol)).to eq(["AAA.PA"])
  end

  it "has no row before the first prices" do
    expect(result("AAA.PA")).to have_attributes(session_date: nil, rows: [])
  end
end
