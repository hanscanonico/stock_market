# frozen_string_literal: true

require "rails_helper"

RSpec.describe InvestmentSimulationCalculator do
  let(:stock) { create(:stock) }
  let(:amount) { 100.0 }
  let(:start_date) { 1.year.ago.to_date }
  let(:end_date) { Date.current }

  describe "#call" do
    context "with valid parameters" do
      let!(:stock_value1) { create(:stock_value, stock: stock, date: 1.year.ago, close: 100.0) }
      let!(:stock_value2) { create(:stock_value, stock: stock, date: 6.months.ago, close: 110.0) }
      let!(:stock_value3) { create(:stock_value, stock: stock, date: Date.current, close: 120.0) }

      it "returns a hash with all calculation results" do
        result = described_class.new(
          stock: stock,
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
          stock: stock,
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
          stock: stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date,
          frequency: :monthly
        ).call

        expect(result[:final_value]).to be > 0
        expect(result[:final_value]).to eq((result[:total_shares] * result[:final_price]).round(2))
      end

      it "calculates gain/loss correctly" do
        result = described_class.new(
          stock: stock,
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
          stock: stock,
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
      it "returns nil when stock is missing" do
        result = described_class.new(
          stock: nil,
          amount: amount,
          start_date: start_date,
          end_date: end_date
        ).call

        expect(result).to be_nil
      end

      it "returns nil when amount is zero or negative" do
        result = described_class.new(
          stock: stock,
          amount: 0,
          start_date: start_date,
          end_date: end_date
        ).call

        expect(result).to be_nil
      end

      it "returns nil when no stock values available" do
        result = described_class.new(
          stock: stock,
          amount: amount,
          start_date: start_date,
          end_date: end_date
        ).call

        expect(result).to be_nil
      end

      it "returns nil when start_date is after end_date" do
        result = described_class.new(
          stock: stock,
          amount: amount,
          start_date: Date.current,
          end_date: 1.year.ago
        ).call

        expect(result).to be_nil
      end
    end

    context "with monthly frequency" do
      let(:test_start_date) { Date.new(2024, 11, 15) }
      let!(:stock_value) { create(:stock_value, stock: stock, date: test_start_date.beginning_of_month, close: 100.0) }

      it "normalizes start_date to beginning of month" do
        result = described_class.new(
          stock: stock,
          amount: amount,
          start_date: test_start_date,
          end_date: end_date,
          frequency: :monthly
        ).call

        expect(result[:start_date]).to eq(test_start_date.beginning_of_month)
      end
    end

    context "with yearly frequency" do
      let(:test_start_date) { Date.new(2024, 6, 15) }
      let!(:stock_value) { create(:stock_value, stock: stock, date: test_start_date.beginning_of_year, close: 100.0) }

      it "normalizes start_date to beginning of year" do
        result = described_class.new(
          stock: stock,
          amount: amount,
          start_date: test_start_date,
          end_date: end_date,
          frequency: :yearly
        ).call

        expect(result[:start_date]).to eq(test_start_date.beginning_of_year)
      end
    end
  end
end
