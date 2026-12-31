# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::DcaScenariosService do
  include ActiveSupport::Testing::TimeHelpers

  let(:coin) { create(:stock, symbol: "COIN-USD", name: "Coin") }
  let(:dates) { (Date.new(2024, 1, 1)..Date.new(2024, 4, 1)).to_a }

  before do
    travel_to(Date.new(2024, 4, 2))
    seed_asset_values(coin, dates) { |date| { close: date.month * 10.0 } }
  end

  it "invests the amount every month and values the shares at the last close" do
    row = described_class.call(symbol: "COIN-USD", amount: 100, start_dates: ["2024-01-01"]).rows.first

    expect(row.investments).to eq(4)
    expect(row.invested).to eq(400)
    expect(row.value.to_f).to be_within(0.01).of(((100 / 10.0) + (100 / 20.0) + (100 / 30.0) + (100 / 40.0)) * 40)
    expect(row.gain_percent.to_f).to be_within(0.01).of(108.33) # 833.33 for 400
  end

  context "with a plan of several years" do
    let(:dates) { (Date.new(2019, 11, 1)..Date.new(2024, 4, 1)).to_a }

    def row(start) = described_class.call(symbol: "COIN-USD", amount: 100, start_dates: [start]).rows.first

    it "gives what it was worth at the last close of each year, and the money paid in by then", :aggregate_failures do
      plan = row("2019-11-01")

      expect(plan.years.transform_values(&:last)).to eq(2019 => 200, 2020 => 1_400, 2021 => 2_600, 2022 => 3_800, 2023 => 5_000, 2024 => 5_400)
      expect(plan.years[2019].first).to be_within(0.01).of(((100 / 110.0) + (100 / 120.0)) * 120)
      expect(plan.years[2024].first).to be_within(0.01).of(plan.value)
      expect(plan.chart.values).to eq(plan.years)
    end

    context "with a last close in the year before" do
      before do
        travel_to(Date.new(2023, 12, 29))
        seed_asset_values(create(:stock, symbol: "WEEK"), (Date.new(2023, 1, 2)..Date.current).select(&:on_weekday?)) { { close: 10 } }
      end

      def years_on(day, start: "2023-02-01")
        travel_to(day)
        described_class.call(symbol: "WEEK", amount: 100, start_dates: [start]).rows.first.years
      end

      it "gives the new year its own purchases, and no place before the first", :aggregate_failures do
        expect(years_on(Date.new(2024, 1, 1))).to eq(2023 => [1_100, 1_100])
        expect(years_on(Date.new(2024, 1, 2))).to eq(2023 => [1_100, 1_100], 2024 => [1_200, 1_200])
        expect(years_on(Date.new(2024, 1, 2), start: "2023-02-15")).to eq(2023 => [1_100, 1_100])
      end

      it "keeps the purchase of December 31 in its year" do
        expect(years_on(Date.new(2024, 1, 2), start: "2023-10-31")).to eq(2023 => [300, 300])
      end
    end

    it "counts no purchase still to come" do
      expect(row("2023-02-15").years.transform_values(&:last)).to eq(2023 => 1_100, 2024 => 1_400)
    end

    it "draws five years at least", :aggregate_failures do
      expect(row("2020-02-01").chart.values.keys).to eq([*2020..2024])
      expect(row("2021-02-01").chart).to be_nil
    end
  end

  it "reads the prices once, however many start dates it is given" do
    coin
    one = count_queries { described_class.call(symbol: "COIN-USD", amount: 100, start_dates: ["2024-01-01"]) }

    expect(count_queries { described_class.call(symbol: "COIN-USD", amount: 100, start_dates: %w[2024-01-01 2024-02-01 2024-03-01]) }).to eq(one)
  end

  it "skips start dates before the history begins" do
    result = described_class.call(symbol: "COIN-USD", amount: 100, start_dates: ["2023-01-01", "2024-02-01"])

    expect(result.rows.map(&:start_date)).to eq([Date.new(2024, 2, 1)])
  end

  context "with no start date inside the history" do
    it "returns nil" do
      expect(described_class.call(symbol: "COIN-USD", amount: 100, start_dates: ["2020-01-01"])).to be_nil
    end
  end

  context "with a zero close on the start date" do
    before { Assets::Value.where(asset: coin, date: Date.new(2024, 3, 25)..).update_all(open: 0, low: 0, close: 0) }

    it "leaves the window out" do
      expect(described_class.call(symbol: "COIN-USD", amount: 100, start_dates: ["2024-03-25"])).to be_nil
    end
  end

  context "with a hole in the history after the start date" do
    before { Assets::Value.where(asset: coin, date: Date.new(2024, 2, 1)..Date.new(2024, 3, 15)).delete_all }

    it "leaves the window out rather than buying at stale prices" do
      expect(described_class.call(symbol: "COIN-USD", amount: 100, start_dates: ["2024-01-01"])).to be_nil
    end
  end
end
