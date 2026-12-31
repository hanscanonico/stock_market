# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::YearlyReturns do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to Time.zone.local(2026, 6, 16, 12) }

  let(:stock) { create(:stock, symbol: "KO", current_price: 20, current_price_date: Date.new(2026, 6, 15)) }

  def store(asset, *closes)
    days = [2022, 2023, 2024, 2025].map { |year| Date.new(year, 12, 30) } << Date.new(2026, 6, 15)
    seed_asset_values(asset, days.last(closes.size)) { |_, i| { close: closes[i] } }
  end

  def years(asset) = described_class.for(asset)&.rows&.map(&:year)

  it "has every full year, then the one under way" do
    store(stock, 10, 12, 9, 18, 20)

    expect(years(stock)).to eq([2023, 2024, 2025, 2026])
  end

  it "stops at the last full year of an asset that is no longer quoted, and says so", :aggregate_failures do
    store(stock, 10, 12, 9, 18, 20)
    stock.update!(current_price_date: Date.new(2026, 3, 2))

    expect(years(stock)).to eq([2023, 2024, 2025])
    expect(described_class.for(stock).as_of).to eq(Date.new(2025, 12, 31))
  end

  it "keeps the year under way of a failed company that is still quoted" do
    stock.update!(symbol: "FNMA")
    store(stock, 10, 12, 9, 18, 20)

    expect(years(stock)).to eq([2023, 2024, 2025, 2026])
  end

  context "with January 1 of the next year" do
    before { travel_to Time.zone.local(2027, 1, 1, 12) }

    { Date.new(2026, 12, 30) => true, Date.new(2026, 12, 31) => false }.each do |last_close, under_way|
      it "takes 2026 as #{under_way ? 'under way' : 'finished'} after the close of #{last_close}" do
        store(stock, 10, 12, 9, 18, 20)
        seed_asset_values(stock, [last_close]) { { close: 21 } }
        stock.update!(current_price_date: last_close)

        expect(described_class.for(stock).rows.last).to have_attributes(year: 2026, ytd: under_way)
      end
    end
  end

  it "waits for three full years" do
    store(stock, 12, 9, 18, 20)

    expect(years(stock)).to be_nil
  end

  it "leaves out a price that fell to zero" do
    store(stock, 10, 12, 0, 18, 20)

    expect(years(stock)).to be_nil
  end

  it "counts the dividends of a stock, which its closes hold, and none of an index", :aggregate_failures do
    index = create(:index, symbol: "^GSPC")
    [stock, index].each { |asset| store(asset, 10, 12, 9, 18, 20) }

    expect(described_class.for(stock)).to be_dividends
    expect(described_class.for(index)).not_to be_dividends
  end

  it "leaves out what nobody holds for its return", :aggregate_failures do
    [create(:interest_rate, symbol: "^TNX"), create(:index, symbol: "^VIX"), create(:foreign_exchange, symbol: "EURUSD=X")].each do |asset|
      store(asset, 10, 12, 9, 18, 20)
      expect(years(asset)).to be_nil
    end
  end
end
