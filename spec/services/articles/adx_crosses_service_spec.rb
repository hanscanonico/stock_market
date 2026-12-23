# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::AdxCrossesService do
  subject(:result) { described_class.call(symbol: "^GSPC") }

  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }

  context "with a rise that turns back, then a fall that turns back" do
    it "counts one cross in each direction, and what followed", :aggregate_failures do
      days = seed_crosses(index)

      expect(result.crosses[:up]).to have_attributes(cases: 1, percent: 0)
      expect(result.crosses[:down]).to have_attributes(cases: 1, percent: 100)
      expect(result).to have_attributes(since: 1990, as_of: days.last)
    end

    it "leaves out the years before 1990", :aggregate_failures do
      days = seed_crosses(index, from: Date.new(1988, 12, 19))
      expect(days.last).to eq(Date.new(1989, 12, 29))
      seed_crosses(index)

      expect(result).to have_attributes(since: 1990, crosses: include(up: have_attributes(cases: 1)))
    end

    it "starts again after a hole in the history" do
      seed_crosses(index)
      seed_crosses(index, from: Date.new(1992, 1, 2))

      expect(result).to have_attributes(since: 1992, crosses: include(up: have_attributes(cases: 1)))
    end
  end

  context "with chosen lines" do
    def lines(adx, plus, minus)
      allow(Indicators::AdxCalculatorService).to receive(:call).and_return(adx: adx, plus_di: plus, minus_di: minus)
    end

    def seed(closes)
      days = (Date.new(1990, 1, 2)..).lazy.select(&:on_weekday?).first(closes.size)
      seed_asset_values(index, days) { |_date, i| { close: closes[i] } }
    end

    let(:closes) { Array.new(60, 100) }

    it "counts a cross on the day the ADX passes 25, not while it stays above or touches 25", :aggregate_failures do
      lines([nil, 20, 25, 26, 30, 25, 24, 25.1] + Array.new(52, 24),
            ([30] * 5) + ([10] * 55), ([10] * 5) + ([30] * 55))
      closes[23] = 101
      seed(closes)

      expect(result.crosses[:up]).to have_attributes(cases: 1, percent: 100)
      expect(result.crosses[:down]).to have_attributes(cases: 1, percent: 0)
      expect(result.any).to have_attributes(cases: 39, percent: be_within(0.001).of(100.0 / 39))
    end

    it "takes the ADX over 14 sessions, from each day's high, low and close" do
      lines([nil] * 60, [30] * 60, [10] * 60)
      seed(closes)
      result

      bar = have_attributes(high: 105, low: 95, close: 100)
      expect(Indicators::AdxCalculatorService).to have_received(:call).with(asset_values: [bar] * 60, period: 14)
    end

    it "leaves out a cross whose 20 sessions aren't over" do
      lines([nil, 20, 26, 20, 26] + Array.new(34, 20) + [26, 20, 26] + Array.new(18, 20),
            ([30] * 3) + ([10] * 57), ([10] * 3) + ([30] * 57))
      seed(closes)

      expect(result.crosses.transform_values(&:cases)).to eq(up: 1, down: 2)
    end

    it "has no result until both directions have a case" do
      lines([nil, 20, 26] + Array.new(57, 20), [30] * 60, [10] * 60)
      seed(closes)

      expect(result).to be_nil
    end
  end

  it "has no result without prices, or without the asset", :aggregate_failures do
    index
    expect(result).to be_nil
    expect(described_class.call(symbol: "^NDX")).to be_nil
  end
end
