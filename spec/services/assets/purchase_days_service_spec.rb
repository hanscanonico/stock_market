# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::PurchaseDaysService do
  let(:index) { create(:index, symbol: "^GSPC", current_price: 100, current_price_date: Date.new(2026, 2, 3)) }

  def seed(closes)
    seed_asset_values(index, closes.keys) { |date, _i| { open: closes[date], close: closes[date] } }
  end

  def weekdays(from, to) = (Date.parse(from)..Date.parse(to)).select(&:on_weekday?)
  def result(years: [1]) = described_class.call(symbol: "^GSPC", years: years)

  context "with a year that ends in January and a few days of February" do
    # Every close is 100, but for the ones each example changes.
    let(:closes) { weekdays("2025-01-31", "2026-02-03").index_with(100) }

    it "adds up what every month bought, at the last close of the last finished month", :aggregate_failures do
      seed(closes.merge(Date.new(2025, 6, 10) => 50, Date.new(2026, 1, 30) => 200))

      expect(result.last_date).to eq(Date.new(2026, 1, 30))
      expect(result.periods.first).to have_attributes(years: 1, paid: 1200)
      # Eleven purchases at 100 and one at 50 are 13 shares; the last session of January is itself at 200.
      expect(result.periods.first.values).to include(1 => 2400, 10 => 2600, :last => 2300)
    end

    it "buys at the next session after a closed day" do
      seed(closes.merge(Date.new(2025, 6, 9) => 50))

      expect(result.periods.first.values).to include(6 => 1200, 7 => 1300, 8 => 1300, 9 => 1300, 10 => 1200)
    end

    it "takes the last session of the month, whatever its date" do
      seed(closes.merge(Date.new(2025, 5, 30) => 50))

      expect(result.periods.first.values).to include(25 => 1200, :last => 1300)
    end

    it "names the best and the worst date, and the gap between them", :aggregate_failures do
      seed(closes.merge(Date.new(2025, 6, 10) => 50, Date.new(2025, 6, 18) => 200, Date.new(2025, 6, 30) => 80))
      period = result.periods.first

      expect(period).to have_attributes(best: 10, worst: 18)
      expect(period.spread).to be_within(0.001).of(13.043)
      expect(period.change_from_first(10)).to be_within(0.001).of(8.333)
      expect(period.change_from_first(:last)).to be_within(0.001).of(2.083)
    end

    it "leaves out a period longer than the history" do
      seed(closes)

      expect(result(years: [1, 2]).periods.map(&:years)).to eq([1])
    end

    it "needs the first day of the first month" do
      seed(closes.reject { |date, _| date < Date.new(2025, 2, 3) })

      expect(result).to be_nil
    end
  end

  it "counts each period back from the last finished month", :aggregate_failures do
    seed(weekdays("2024-01-31", "2026-02-03").index_with { |date| date < Date.new(2025, 2, 1) ? 50 : 100 })
    one_year, two_years = result(years: [1, 2]).periods

    expect(one_year.values[1]).to eq(1200)
    expect(two_years.values[1]).to eq(3600)
  end

  context "with a hole in the history" do
    it "starts after it" do
      dates = weekdays("2022-01-31", "2024-06-28") + weekdays("2024-09-02", "2026-02-03")
      seed(dates.index_with(100))

      expect(result(years: [1, 2]).periods.map(&:years)).to eq([1])
    end
  end

  it "gives nothing without the index" do
    expect(result).to be_nil
  end

  it "gives nothing without a finished month" do
    seed(weekdays("2026-02-02", "2026-02-03").index_with(100))

    expect(result).to be_nil
  end
end
