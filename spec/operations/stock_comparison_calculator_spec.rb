# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockComparisonStatsCalculator do
  let(:main_stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:comparison_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

  describe "#call" do
    context "when both stocks have sufficient data" do
      let(:main_stock_values) do
        [
          create(:stock_value, stock: main_stock, date: 10.days.ago, close: 100.0),
          create(:stock_value, stock: main_stock, date: 5.days.ago, close: 110.0),
          create(:stock_value, stock: main_stock, date: Date.current, close: 120.0)
        ]
      end

      let(:comparison_stock_values) do
        [
          create(:stock_value, stock: comparison_stock, date: 10.days.ago, close: 200.0),
          create(:stock_value, stock: comparison_stock, date: 5.days.ago, close: 210.0),
          create(:stock_value, stock: comparison_stock, date: Date.current, close: 220.0)
        ]
      end

      let(:calculator) do
        described_class.new(
          main_stock_values: main_stock_values,
          comparison_stock_values: comparison_stock_values
        )
      end

      it "returns a hash with main, comparison, and difference stats" do
        result = calculator.call

        expect(result).to be_a(Hash)
        expect(result.keys).to contain_exactly(:main, :comparison, :difference)
      end

      it "calculates main stock stats correctly" do
        result = calculator.call

        expect(result[:main][:first_price]).to eq(100.0)
        expect(result[:main][:last_price]).to eq(120.0)
        expect(result[:main][:change]).to eq(20.0)
        expect(result[:main][:percent_change]).to eq(20.0)
      end

      it "calculates comparison stock stats correctly" do
        result = calculator.call

        expect(result[:comparison][:first_price]).to eq(200.0)
        expect(result[:comparison][:last_price]).to eq(220.0)
        expect(result[:comparison][:change]).to eq(20.0)
        expect(result[:comparison][:percent_change]).to eq(10.0)
      end

      it "calculates difference stats correctly" do
        result = calculator.call

        # Main: 20%, Comparison: 10%, Difference: 10%
        expect(result[:difference][:performance]).to eq(10.0)
        # Main: $120, Comparison: $220, Difference: -$100
        expect(result[:difference][:price]).to eq(-100.0)
      end

      context "when main stock performs worse" do
        let(:main_stock_values) do
          [
            create(:stock_value, stock: main_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, stock: main_stock, date: Date.current, close: 90.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, stock: comparison_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, stock: comparison_stock, date: Date.current, close: 110.0)
          ]
        end

        it "calculates negative performance difference" do
          result = calculator.call

          # Main: -10%, Comparison: +10%, Difference: -20%
          expect(result[:difference][:performance]).to eq(-20.0)
        end
      end

      context "when prices decrease" do
        let(:main_stock_values) do
          [
            create(:stock_value, stock: main_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, stock: main_stock, date: Date.current, close: 80.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, stock: comparison_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, stock: comparison_stock, date: Date.current, close: 90.0)
          ]
        end

        it "calculates negative percent changes" do
          result = calculator.call

          expect(result[:main][:percent_change]).to eq(-20.0)
          expect(result[:comparison][:percent_change]).to eq(-10.0)
        end
      end
    end

    context "when main stock has insufficient data" do
      let(:main_stock_values) do
        [create(:stock_value, stock: main_stock, date: Date.current, close: 100.0)]
      end

      let(:comparison_stock_values) do
        [
          create(:stock_value, stock: comparison_stock, date: 10.days.ago, close: 200.0),
          create(:stock_value, stock: comparison_stock, date: Date.current, close: 220.0)
        ]
      end

      it "returns nil" do
        calculator = described_class.new(
          main_stock_values: main_stock_values,
          comparison_stock_values: comparison_stock_values
        )

        expect(calculator.call).to be_nil
      end
    end

    context "when comparison stock has insufficient data" do
      let(:main_stock_values) do
        [
          create(:stock_value, stock: main_stock, date: 10.days.ago, close: 100.0),
          create(:stock_value, stock: main_stock, date: Date.current, close: 120.0)
        ]
      end

      let(:comparison_stock_values) do
        [create(:stock_value, stock: comparison_stock, date: Date.current, close: 200.0)]
      end

      it "returns nil" do
        calculator = described_class.new(
          main_stock_values: main_stock_values,
          comparison_stock_values: comparison_stock_values
        )

        expect(calculator.call).to be_nil
      end
    end

    context "when both stocks have insufficient data" do
      let(:main_stock_values) do
        [create(:stock_value, stock: main_stock, date: Date.current, close: 100.0)]
      end

      let(:comparison_stock_values) do
        [create(:stock_value, stock: comparison_stock, date: Date.current, close: 200.0)]
      end

      it "returns nil" do
        calculator = described_class.new(
          main_stock_values: main_stock_values,
          comparison_stock_values: comparison_stock_values
        )

        expect(calculator.call).to be_nil
      end
    end

    context "with edge cases" do
      context "when first price is zero" do
        let(:main_stock_values) do
          [
            create(:stock_value, stock: main_stock, date: 10.days.ago, close: 0.0),
            create(:stock_value, stock: main_stock, date: Date.current, close: 100.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, stock: comparison_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, stock: comparison_stock, date: Date.current, close: 110.0)
          ]
        end

        it "handles division by zero gracefully" do
          calculator = described_class.new(
            main_stock_values: main_stock_values,
            comparison_stock_values: comparison_stock_values
          )

          result = calculator.call
          expect(result[:main][:percent_change]).to be_infinite
        end
      end

      context "when prices are equal" do
        let(:main_stock_values) do
          [
            create(:stock_value, stock: main_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, stock: main_stock, date: Date.current, close: 100.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, stock: comparison_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, stock: comparison_stock, date: Date.current, close: 100.0)
          ]
        end

        it "calculates zero percent change" do
          calculator = described_class.new(
            main_stock_values: main_stock_values,
            comparison_stock_values: comparison_stock_values
          )

          result = calculator.call

          expect(result[:main][:percent_change]).to eq(0.0)
          expect(result[:comparison][:percent_change]).to eq(0.0)
          expect(result[:difference][:performance]).to eq(0.0)
        end
      end
    end
  end

  describe ".align_comparison_data" do
    let(:main_stock_values) do
      [
        create(:stock_value, stock: main_stock, date: Date.parse("2024-01-01"), close: 100.0),
        create(:stock_value, stock: main_stock, date: Date.parse("2024-01-02"), close: 110.0),
        create(:stock_value, stock: main_stock, date: Date.parse("2024-01-03"), close: 120.0)
      ]
    end

    let(:comparison_stock_values) do
      [
        create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-01"), close: 200.0),
        create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-03"), close: 220.0)
      ]
    end

    it "aligns comparison data with main stock dates" do
      result = described_class.align_comparison_data(main_stock_values, comparison_stock_values)

      expect(result).to eq([200.0, nil, 220.0])
    end

    context "when comparison stock has matching dates" do
      let(:comparison_stock_values) do
        [
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-01"), close: 200.0),
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-02"), close: 210.0),
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-03"), close: 220.0)
        ]
      end

      it "returns all matching values" do
        result = described_class.align_comparison_data(main_stock_values, comparison_stock_values)

        expect(result).to eq([200.0, 210.0, 220.0])
      end
    end

    context "when comparison stock has no matching dates" do
      let(:comparison_stock_values) do
        [
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-10"), close: 200.0),
          create(:stock_value, stock: comparison_stock, date: Date.parse("2024-01-11"), close: 210.0)
        ]
      end

      it "returns array of nil values" do
        result = described_class.align_comparison_data(main_stock_values, comparison_stock_values)

        expect(result).to eq([nil, nil, nil])
      end
    end
  end
end
