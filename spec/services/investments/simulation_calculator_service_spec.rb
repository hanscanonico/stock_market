# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::SimulationCalculatorService do
  let(:stock) { create(:stock) }
  let(:amount) { 100.0 }
  let(:start_date) { 1.year.ago.to_date }
  let(:end_date) { Date.current }

  describe "#call" do
    context "with valid parameters" do
      let!(:stock_value1) { create(:stock_value, asset: stock, date: 1.year.ago, open: 100.0, high: 105.0, low: 95.0, close: 100.0) }
      let!(:stock_value2) { create(:stock_value, asset: stock, date: 6.months.ago, open: 110.0, high: 115.0, low: 105.0, close: 110.0) }
      let!(:stock_value3) { create(:stock_value, asset: stock, date: Date.current, open: 120.0, high: 125.0, low: 115.0, close: 120.0) }

      it "returns a hash with all calculation results" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: :monthly
        ).call

        expect(result).to be_a(Hash)
        expect(result).to include(
          :total_invested,
          :final_value,
          :gain_loss,
          :gain_loss_percent,
          :total_shares,
          :average_price,
          :final_price,
          :start_date,
          :end_date,
          :frequency,
          :investment_count,
          :chart_data
        )
      end

      it "calculates total invested correctly" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: :monthly
        ).call

        expect(result[:total_invested]).to be > 0
        expect(result[:total_invested]).to eq(result[:investment_count] * amount)
      end

      it "calculates final value correctly" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: :monthly
        ).call

        expect(result[:final_value]).to be > 0
        expect(result[:final_value]).to eq((result[:total_shares] * result[:final_price]).round(2))
      end

      it "uses price on end_date for final_price, not latest price" do
        test_stock = create(:stock)
        past_end_date = Date.new(2023, 6, 15)
        past_price = 90.0
        current_price = 120.0

        create(:stock_value, asset: test_stock, date: past_end_date, open: 90.0, high: 95.0, low: 85.0, close: past_price)
        create(:stock_value, asset: test_stock, date: Date.new(2024, 1, 15), open: 120.0, high: 125.0, low: 115.0, close: current_price)
        create(:stock_value, asset: test_stock, date: Date.new(2023, 1, 15), open: 85.0, high: 90.0, low: 80.0, close: 85.0)

        result = described_class.new(
          asset: test_stock,
          amount: amount,
          start_date: Date.new(2023, 1, 15),
          end_date: past_end_date,
          frequency: :monthly
        ).call

        expect(result[:final_price]).to eq(past_price)
        expect(result[:final_price]).not_to eq(current_price)
      end

      it "calculates gain/loss correctly" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: :monthly
        ).call

        expected_gain_loss = result[:final_value] - result[:total_invested]
        expect(result[:gain_loss]).to eq(expected_gain_loss.round(2))
      end

      it "includes chart data" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: :monthly
        ).call

        expect(result[:chart_data]).to be_a(Hash)
        expect(result[:chart_data]).to include(:labels, :datasets)
        expect(result[:chart_data][:datasets].length).to eq(2)
      end
    end

    context "with invalid parameters" do
      context "when stock is missing" do
        it "returns nil" do
          result = described_class.new(
            asset: nil,
            amount: amount,
            start_date: start_date,
            end_date: end_date
          ).call

          expect(result).to be_nil
        end
      end

      context "when amount is zero" do
        it "returns nil" do
          result = described_class.new(
            asset: stock,
            amount: 0,
            start_date: start_date,
            end_date: end_date
          ).call

          expect(result).to be_nil
        end
      end

      context "when amount is negative" do
        it "returns nil" do
          result = described_class.new(
            asset: stock,
            amount: -100,
            start_date: start_date,
            end_date: end_date
          ).call

          expect(result).to be_nil
        end
      end

      context "when no stock values available" do
        it "returns nil" do
          result = described_class.new(
            asset: stock,
            amount: amount,
            start_date: start_date,
            end_date: end_date
          ).call

          expect(result).to be_nil
        end
      end

      context "when start_date is after end_date" do
        it "returns nil" do
          result = described_class.new(
            asset: stock,
            amount: amount,
            start_date: Date.current,
            end_date: 1.year.ago
          ).call

          expect(result).to be_nil
        end
      end

      context "when start_date is nil" do
        it "returns nil" do
          result = described_class.new(
            asset: stock,
            amount: amount,
            start_date: nil,
            end_date: end_date
          ).call

          expect(result).to be_nil
        end
      end
    end

    context "with bars from long before the start" do
      it "buys from the start only" do
        create(:stock_value, asset: stock, date: Date.new(2020, 1, 2), close: 50.0)
        create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 100.0)
        result = described_class.call(asset: stock, amount: amount, start_date: Date.new(2024, 3, 1),
                                      end_date: Date.new(2024, 4, 15))

        expect(result).to include(investment_count: 2, start_date: Date.new(2024, 3, 1))
      end
    end

    context "with purchases dated before the first bar" do
      before do
        create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 100.0)
        create(:stock_value, asset: stock, date: Date.new(2024, 4, 15), close: 100.0)
      end

      it "makes only the purchases that have a price, and starts at the first" do
        result = described_class.call(asset: stock, amount: amount, start_date: Date.new(2024, 1, 1),
                                      end_date: Date.new(2024, 4, 15))

        expect(result).to include(investment_count: 2, total_invested: 200.0, total_shares: 2.0, final_value: 200.0,
                                  gain_loss: 0.0, gain_loss_percent: 0.0, average_price: 100.0,
                                  start_date: Date.new(2024, 3, 1))
      end

      it "tries no month before the one of the first bar" do
        start = Date.new(1500, 1, 1)
        allow(start).to receive(:>>).and_call_original
        described_class.call(asset: stock, amount: amount, start_date: start, end_date: Date.new(2024, 4, 15))

        expect(start).to have_received(:>>).at_most(3).times
      end

      context "with every purchase before the first bar" do
        it "returns nil" do
          expect(described_class.call(asset: stock, amount: amount, start_date: Date.new(2023, 1, 1),
                                      end_date: Date.new(2023, 6, 1))).to be_nil
        end
      end
    end

    context "with closes under a cent" do
      before do
        create(:stock_value, asset: stock, date: Date.new(2024, 1, 2), low: 0, close: 0.002)
        create(:stock_value, asset: stock, date: Date.new(2024, 2, 2), low: 0, close: 0.006)
      end

      it "keeps the decimals of the average price" do
        result = described_class.call(asset: stock, amount: amount, start_date: Date.new(2024, 1, 2),
                                      end_date: Date.new(2024, 2, 15))

        expect(result[:average_price]).to be_within(1e-9).of(0.003)
      end
    end

    context "with non-positive closes" do
      before do
        seed_asset_values(stock, [Date.new(2024, 1, 2), Date.new(2024, 2, 2), Date.new(2024, 3, 1)]) do |_date, i|
          { open: 1.0, low: -10.0, close: [-5.0, 0.0, 50.0][i] }
        end
        stock.reload
      end

      it "skips the purchases priced at zero or below" do
        result = described_class.call(asset: stock, amount: amount, start_date: Date.new(2024, 1, 2),
                                      end_date: Date.new(2024, 3, 15))

        expect(result).to include(investment_count: 1, total_invested: 100.0, total_shares: 2.0, final_value: 100.0,
                                  gain_loss: 0.0, gain_loss_percent: 0.0, average_price: 50.0)
      end

      context "with no positive close at any purchase" do
        it "returns nil" do
          expect(described_class.call(asset: stock, amount: amount, start_date: Date.new(2024, 1, 2),
                                      end_date: Date.new(2024, 3, 1))).to be_nil
        end
      end
    end

    context "with string date parameters" do
      let!(:stock_value) { create(:stock_value, asset: stock, date: Date.new(2024, 6, 15), open: 100.0, high: 105.0, low: 95.0, close: 100.0) }

      it "parses string start_date correctly" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: "2024-06-15",
          end_date: Date.new(2024, 6, 15),
          frequency: :monthly
        ).call

        expect(result).to be_present
        expect(result[:start_date]).to eq(Date.new(2024, 6, 15))
      end

      it "parses string end_date correctly" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: Date.new(2024, 6, 15),
          end_date: "2024-06-15",
          frequency: :monthly
        ).call

        expect(result).to be_present
        expect(result[:end_date]).to eq(Date.new(2024, 6, 15))
      end

      it "handles both dates as strings" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: "2024-06-15",
          end_date: "2024-06-15",
          frequency: :monthly
        ).call

        expect(result).to be_present
      end
    end
  end
end
