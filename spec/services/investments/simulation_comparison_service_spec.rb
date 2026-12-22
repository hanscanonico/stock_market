# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::SimulationComparisonService do
  let(:main_stock) { create(:stock, name: "Apple Inc.", symbol: "AAPL") }
  let(:comparison_stock) { create(:stock, name: "Microsoft Corp.", symbol: "MSFT") }
  let(:amount) { 100.0 }
  let(:start_date) { 1.year.ago.to_date }
  let(:end_date) { Date.current }
  let(:frequency) { :monthly }

  let(:main_result) do
    Investments::SimulationCalculatorService.call(
      asset: main_stock,
      amount: amount,
      start_date: start_date,
      end_date: end_date,
      frequency: frequency
    )
  end

  describe "#call" do
    context "when main_result is nil" do
      it "returns nil" do
        result = described_class.new(
          main_result: nil,
          comparison_asset: comparison_stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: frequency
        ).call

        expect(result).to be_nil
      end
    end

    context "when comparison calculation fails" do
      let!(:main_stock_value) { create(:stock_value, asset: main_stock, date: start_date, close: 100.0) }

      it "returns main_result unchanged" do
        # comparison_stock has no stock values, so calculation will fail
        result = described_class.new(
          main_result: main_result,
          comparison_asset: comparison_stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: frequency
        ).call

        expect(result).to eq(main_result)
        expect(result[:comparison]).to be_nil
      end
    end

    context "with the comparison asset priced only after the period" do
      let(:start_date) { Date.new(2024, 3, 1) }
      let(:end_date) { Date.new(2024, 4, 15) }

      before do
        create(:stock_value, asset: main_stock, date: start_date, close: 100.0)
        create(:stock_value, asset: comparison_stock, date: Date.new(2024, 6, 3), close: 50.0)
      end

      it "returns the main result alone" do
        result = described_class.call(main_result: main_result, comparison_asset: comparison_stock, amount: amount,
                                      start_date: start_date, end_date: end_date, frequency: frequency)

        expect(result).to eq(main_result)
      end
    end

    context "when comparison calculation succeeds" do
      let!(:main_stock_value1) { create(:stock_value, asset: main_stock, date: start_date, close: 100.0) }
      let!(:main_stock_value2) { create(:stock_value, asset: main_stock, date: end_date, close: 120.0) }
      let!(:comparison_stock_value1) { create(:stock_value, asset: comparison_stock, date: start_date, close: 200.0) }
      let!(:comparison_stock_value2) { create(:stock_value, asset: comparison_stock, date: end_date, close: 240.0) }

      it "merges comparison result into main result" do
        result = described_class.new(
          main_result: main_result,
          comparison_asset: comparison_stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: frequency
        ).call

        expect(result[:comparison]).to be_a(Hash)
        expect(result[:comparison]).to include(:total_invested, :final_value, :chart_data)
      end

      it "merges chart data with comparison dataset" do
        result = described_class.new(
          main_result: main_result,
          comparison_asset: comparison_stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: frequency
        ).call

        chart_data = result[:chart_data]
        expect(chart_data[:datasets].length).to eq(3) # Cumulative Invested + Portfolio Value + Comparison Portfolio Value
        comparison_dataset = chart_data[:datasets].find { |d| d[:label].include?("Microsoft") }
        expect(comparison_dataset).to be_present
        expect(comparison_dataset[:label]).to eq("Microsoft Corp. Portfolio Value")
      end

      it "preserves main result data" do
        result = described_class.new(
          main_result: main_result,
          comparison_asset: comparison_stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: frequency
        ).call

        expect(result[:total_invested]).to eq(main_result[:total_invested])
        expect(result[:final_value]).to eq(main_result[:final_value])
        expect(result[:start_date]).to eq(main_result[:start_date])
      end
    end

    context "when comparison chart data is invalid" do
      let!(:main_stock_value) { create(:stock_value, asset: main_stock, date: start_date, close: 100.0) }
      let!(:comparison_stock_value) { create(:stock_value, asset: comparison_stock, date: start_date, close: 200.0) }

      context "when comparison has no labels" do
        it "returns main chart data" do
          comparison_result = main_result.dup
          comparison_result[:chart_data] = { labels: [], datasets: [] }

          result = described_class.new(
            main_result: main_result,
            comparison_asset: comparison_stock,
            amount: amount,
            start_date: start_date,
            end_date: end_date,
            frequency: frequency
          ).call

          expect(result[:chart_data]).to be_present
        end
      end
    end

    context "when aligning comparison data" do
      let!(:main_stock_value1) { create(:stock_value, asset: main_stock, date: start_date, close: 100.0) }
      let!(:main_stock_value2) { create(:stock_value, asset: main_stock, date: start_date + 6.months, close: 110.0) }
      let!(:main_stock_value3) { create(:stock_value, asset: main_stock, date: end_date, close: 120.0) }
      let!(:comparison_stock_value1) { create(:stock_value, asset: comparison_stock, date: start_date, close: 200.0) }
      let!(:comparison_stock_value2) { create(:stock_value, asset: comparison_stock, date: end_date, close: 240.0) }

      it "aligns comparison data to main data dates" do
        result = described_class.new(
          main_result: main_result,
          comparison_asset: comparison_stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: frequency
        ).call

        chart_data = result[:chart_data]
        main_labels = chart_data[:labels]
        comparison_dataset = chart_data[:datasets].find { |d| d[:label].include?("Microsoft") }

        expect(comparison_dataset[:data].length).to eq(main_labels.length)
      end
    end

    context "with the French locale" do
      around { |example| I18n.with_locale(:fr) { example.run } }

      let!(:main_stock_value) { create(:stock_value, asset: main_stock, date: start_date, close: 100.0) }
      let!(:comparison_stock_value) { create(:stock_value, asset: comparison_stock, date: start_date, close: 200.0) }

      it "labels the comparison series in French and fills it" do
        result = described_class.new(
          main_result: main_result,
          comparison_asset: comparison_stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: frequency
        ).call

        comparison_dataset = result[:chart_data][:datasets].last
        expect(comparison_dataset[:label]).to eq("Valeur du portefeuille Microsoft Corp.")
        expect(comparison_dataset[:data].compact).not_to be_empty
      end
    end
  end
end
