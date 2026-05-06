# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetComparisonStatsCalculatorService do
  let(:main_stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:comparison_asset) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.") }

  describe "#call" do
    context "when both stocks have sufficient data" do
      let(:main_stock_values) do
        [
          create(:stock_value, asset: main_stock, date: 10.days.ago, close: 100.0),
          create(:stock_value, asset: main_stock, date: 5.days.ago, close: 110.0),
          create(:stock_value, asset: main_stock, date: Date.current, close: 120.0)
        ]
      end

      let(:comparison_stock_values) do
        [
          create(:stock_value, asset: comparison_asset, date: 10.days.ago, close: 200.0),
          create(:stock_value, asset: comparison_asset, date: 5.days.ago, close: 210.0),
          create(:stock_value, asset: comparison_asset, date: Date.current, close: 220.0)
        ]
      end

      let(:calculator) do
        described_class.new(
          main_asset_values: main_stock_values,
          comparison_asset_values: comparison_stock_values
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
            create(:stock_value, asset: main_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: main_stock, date: Date.current, close: 90.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, asset: comparison_asset, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: comparison_asset, date: Date.current, close: 110.0)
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
            create(:stock_value, asset: main_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: main_stock, date: Date.current, close: 80.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, asset: comparison_asset, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: comparison_asset, date: Date.current, close: 90.0)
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
        [create(:stock_value, asset: main_stock, date: Date.current, close: 100.0)]
      end

      let(:comparison_stock_values) do
        [
          create(:stock_value, asset: comparison_asset, date: 10.days.ago, close: 200.0),
          create(:stock_value, asset: comparison_asset, date: Date.current, close: 220.0)
        ]
      end

      it "returns nil" do
        calculator = described_class.new(
          main_asset_values: main_stock_values,
          comparison_asset_values: comparison_stock_values
        )

        expect(calculator.call).to be_nil
      end
    end

    context "when comparison stock has insufficient data" do
      let(:main_stock_values) do
        [
          create(:stock_value, asset: main_stock, date: 10.days.ago, close: 100.0),
          create(:stock_value, asset: main_stock, date: Date.current, close: 120.0)
        ]
      end

      let(:comparison_stock_values) do
        [create(:stock_value, asset: comparison_asset, date: Date.current, close: 200.0)]
      end

      it "returns nil" do
        calculator = described_class.new(
          main_asset_values: main_stock_values,
          comparison_asset_values: comparison_stock_values
        )

        expect(calculator.call).to be_nil
      end
    end

    context "when both stocks have insufficient data" do
      let(:main_stock_values) do
        [create(:stock_value, asset: main_stock, date: Date.current, close: 100.0)]
      end

      let(:comparison_stock_values) do
        [create(:stock_value, asset: comparison_asset, date: Date.current, close: 200.0)]
      end

      it "returns nil" do
        calculator = described_class.new(
          main_asset_values: main_stock_values,
          comparison_asset_values: comparison_stock_values
        )

        expect(calculator.call).to be_nil
      end
    end

    context "with edge cases" do
      context "when first price is zero" do
        let(:main_stock_values) do
          [
            create(:stock_value, asset: main_stock, date: 10.days.ago, open: 0.0, high: 5.0, low: 0.0, close: 0.0),
            create(:stock_value, asset: main_stock, date: Date.current, close: 100.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, asset: comparison_asset, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: comparison_asset, date: Date.current, close: 110.0)
          ]
        end

        it "handles division by zero gracefully" do
          calculator = described_class.new(
            main_asset_values: main_stock_values,
            comparison_asset_values: comparison_stock_values
          )

          result = calculator.call
          expect(result[:main][:percent_change]).to be_infinite
        end
      end

      context "when prices are equal" do
        let(:main_stock_values) do
          [
            create(:stock_value, asset: main_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: main_stock, date: Date.current, close: 100.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, asset: comparison_asset, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: comparison_asset, date: Date.current, close: 100.0)
          ]
        end

        it "calculates zero percent change" do
          calculator = described_class.new(
            main_asset_values: main_stock_values,
            comparison_asset_values: comparison_stock_values
          )

          result = calculator.call

          expect(result[:main][:percent_change]).to eq(0.0)
          expect(result[:comparison][:percent_change]).to eq(0.0)
          expect(result[:difference][:performance]).to eq(0.0)
        end
      end

      context "when stocks have different date ranges" do
        let(:main_stock_values) do
          [
            create(:stock_value, asset: main_stock, date: 15.days.ago, close: 90.0),
            create(:stock_value, asset: main_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: main_stock, date: 5.days.ago, close: 110.0),
            create(:stock_value, asset: main_stock, date: Date.current, close: 120.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            # Missing 15 days ago - should be ignored
            create(:stock_value, asset: comparison_asset, date: 10.days.ago, close: 200.0),
            create(:stock_value, asset: comparison_asset, date: 5.days.ago, close: 210.0),
            create(:stock_value, asset: comparison_asset, date: Date.current, close: 220.0)
            # Missing some future date - should be ignored
          ]
        end

        let(:calculator) do
          described_class.new(
            main_asset_values: main_stock_values,
            comparison_asset_values: comparison_stock_values
          )
        end

        it "only compares dates where both stocks have data" do
          result = calculator.call

          # Should only use dates 10 days ago, 5 days ago, and today
          # Main: 100 -> 120 (20% increase)
          expect(result[:main][:first_price]).to eq(100.0)
          expect(result[:main][:last_price]).to eq(120.0)
          expect(result[:main][:percent_change]).to eq(20.0)

          # Comparison: 200 -> 220 (10% increase)
          expect(result[:comparison][:first_price]).to eq(200.0)
          expect(result[:comparison][:last_price]).to eq(220.0)
          expect(result[:comparison][:percent_change]).to eq(10.0)

          # Difference: 20% - 10% = 10%
          expect(result[:difference][:performance]).to eq(10.0)
        end
      end

      context "when stocks have no overlapping dates" do
        let(:main_stock_values) do
          [
            create(:stock_value, asset: main_stock, date: 10.days.ago, close: 100.0),
            create(:stock_value, asset: main_stock, date: 5.days.ago, close: 110.0)
          ]
        end

        let(:comparison_stock_values) do
          [
            create(:stock_value, asset: comparison_asset, date: 3.days.ago, close: 200.0),
            create(:stock_value, asset: comparison_asset, date: Date.current, close: 210.0)
          ]
        end

        let(:calculator) do
          described_class.new(
            main_asset_values: main_stock_values,
            comparison_asset_values: comparison_stock_values
          )
        end

        context "when there are no matching dates" do
          it "returns nil" do
            result = calculator.call

            expect(result).to be_nil
          end
        end
      end
    end
  end
end
