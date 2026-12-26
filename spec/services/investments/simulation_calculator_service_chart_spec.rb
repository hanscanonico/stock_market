# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::SimulationCalculatorService do
  subject(:result) do
    described_class.new(asset: stock, amount: 100.0, start_date: Date.new(2024, 1, 6), end_date: end_date,
                        frequency: :monthly).call
  end

  let(:stock) { create(:stock) }
  let(:closes) do
    { "2024-01-05" => 100.0, "2024-01-08" => 110.0, "2024-02-06" => 125.0, "2024-03-06" => 200.0,
      "2024-04-05" => 250.0, "2024-04-08" => 260.0, "2024-04-10" => 300.0 }
  end
  let(:invested_series) { result[:chart_data][:datasets].find { |d| d[:key] == :cumulative_invested }[:data] }
  let(:value_series) { result[:chart_data][:datasets].find { |d| d[:key] == :portfolio_value }[:data] }

  before do
    closes.each { |date, close| create(:stock_value, asset: stock, date: Date.parse(date), close: close) }
  end

  describe "chart and summary agreement" do
    context "with investment dates falling on non-trading days" do
      let(:end_date) { Date.new(2024, 4, 10) }

      it "summarises every scheduled investment" do
        expect(result).to include(investment_count: 4, total_invested: 400.0, total_shares: 2.7, final_value: 810.0)
      end

      it "credits a non-trading-day investment on the next trading day" do
        expect(result[:chart_data][:labels]).to eq(%w[2024-01-08 2024-02-06 2024-03-06 2024-04-05 2024-04-08 2024-04-10])
        expect(invested_series).to eq([100.0, 200.0, 300.0, 300.0, 400.0, 400.0])
      end

      it "names its two lines, the money invested in dashes", :aggregate_failures do
        invested, value = result[:chart_data][:datasets]

        expect(invested).to include(name: "Invested", borderDash: [6, 4])
        expect(value[:name]).to eq(stock.common_name)
        expect(value).not_to include(:borderDash)
      end

      it "values the chart with the shares the summary bought" do
        expect(value_series).to eq([110.0, 225.0, 460.0, 575.0, 702.0, 810.0])
      end
    end

    context "with the last investment after the last trading day" do
      let(:end_date) { Date.new(2024, 4, 7) }

      it "ends the chart on the summary's totals" do
        expect(result).to include(total_invested: 400.0, final_value: 675.0)
        expect(invested_series.last).to eq(400.0)
        expect(value_series.last).to eq(675.0)
      end
    end
  end

  describe "purchases dated before the first bar" do
    subject(:result) do
      described_class.call(asset: stock, amount: 100.0, start_date: Date.new(2024, 1, 1), end_date: end_date)
    end

    let(:closes) { { "2024-03-01" => 100.0, "2024-04-15" => 100.0 } }
    let(:end_date) { Date.new(2024, 4, 15) }

    it "leaves them out of the invested line" do
      expect(result[:chart_data][:labels]).to eq(%w[2024-03-01 2024-04-15])
      expect(invested_series).to eq([100.0, 200.0])
      expect(value_series).to eq([100.0, 200.0])
    end
  end

  describe "chart labels" do
    let(:end_date) { Date.new(2024, 4, 10) }

    context "with the French locale" do
      around { |example| I18n.with_locale(:fr) { example.run } }

      it "names the money invested in French, and the other series after its asset" do
        expect(result[:chart_data][:datasets].pluck(:label)).to eq(["Argent investi", stock.symbol])
      end
    end
  end
end
