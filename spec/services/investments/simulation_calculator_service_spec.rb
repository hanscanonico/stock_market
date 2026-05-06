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

    context "with monthly frequency" do
      let(:test_start_date) { Date.new(2024, 11, 15) }
      let!(:stock_value) { create(:stock_value, asset: stock, date: test_start_date, open: 100.0, high: 105.0, low: 95.0, close: 100.0) }

      it "preserves exact start_date" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: test_start_date,
          end_date: end_date,
          frequency: :monthly
        ).call

        expect(result[:start_date]).to eq(test_start_date)
      end
    end

    context "with yearly frequency" do
      let(:test_start_date) { Date.new(2024, 6, 15) }
      let!(:stock_value) { create(:stock_value, asset: stock, date: test_start_date, open: 100.0, high: 105.0, low: 95.0, close: 100.0) }

      it "preserves exact start_date" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: test_start_date,
          end_date: end_date,
          frequency: :yearly
        ).call

        expect(result[:start_date]).to eq(test_start_date)
      end

      it "counts one investment per year, not counting end_date as an investment" do
        yearly_stock = create(:stock)
        create(:stock_value, asset: yearly_stock, date: Date.new(2022, 1, 15), open: 100.0, high: 105.0, low: 95.0, close: 100.0)
        create(:stock_value, asset: yearly_stock, date: Date.new(2023, 1, 15), open: 110.0, high: 115.0, low: 105.0, close: 110.0)
        create(:stock_value, asset: yearly_stock, date: Date.new(2024, 1, 15), open: 120.0, high: 125.0, low: 115.0, close: 120.0)

        result = described_class.new(
          asset: yearly_stock,
          amount: amount,
          start_date: Date.new(2022, 1, 15),
          end_date: Date.new(2024, 1, 15),
          frequency: :yearly
        ).call

        # end_date is exactly 2 years after start — end_date is the valuation date, not an investment date
        expect(result[:investment_count]).to eq(2)
        expect(result[:total_invested]).to eq(amount * 2)
      end

      it "counts 3 investments with end_date beyond the 2-year mark" do
        yearly_stock = create(:stock)
        create(:stock_value, asset: yearly_stock, date: Date.new(2022, 1, 15), open: 100.0, high: 105.0, low: 95.0, close: 100.0)
        create(:stock_value, asset: yearly_stock, date: Date.new(2023, 1, 15), open: 110.0, high: 115.0, low: 105.0, close: 110.0)
        create(:stock_value, asset: yearly_stock, date: Date.new(2024, 1, 15), open: 120.0, high: 125.0, low: 115.0, close: 120.0)

        result = described_class.new(
          asset: yearly_stock,
          amount: amount,
          start_date: Date.new(2022, 1, 15),
          end_date: Date.new(2024, 6, 1),
          frequency: :yearly
        ).call

        expect(result[:investment_count]).to eq(3)
        expect(result[:total_invested]).to eq(amount * 3)
      end
    end

    context "with leap year and yearly frequency" do
      it "advances Feb 29 to Feb 28 in a non-leap year, not counting end_date as investment" do
        leap_stock = create(:stock)
        create(:stock_value, asset: leap_stock, date: Date.new(2024, 2, 29), open: 100.0, high: 105.0, low: 95.0, close: 100.0)
        create(:stock_value, asset: leap_stock, date: Date.new(2025, 2, 28), open: 110.0, high: 115.0, low: 105.0, close: 110.0)

        result = described_class.new(
          asset: leap_stock,
          amount: amount,
          start_date: Date.new(2024, 2, 29),
          end_date: Date.new(2025, 2, 28),
          frequency: :yearly
        ).call

        # end_date equals the next investment date — only 1 investment on start_date
        expect(result[:investment_count]).to eq(1)
        expect(result[:total_invested]).to eq(amount)
      end
    end

    context "with edge case dates" do
      let(:test_start_date) { Date.new(2024, 1, 31) }
      let(:test_end_date) { Date.new(2024, 3, 31) }
      let!(:stock_value1) { create(:stock_value, asset: stock, date: Date.new(2024, 1, 31), open: 100.0, high: 105.0, low: 95.0, close: 100.0) }
      let!(:stock_value2) { create(:stock_value, asset: stock, date: Date.new(2024, 2, 29), open: 110.0, high: 115.0, low: 105.0, close: 110.0) }
      let!(:stock_value3) { create(:stock_value, asset: stock, date: Date.new(2024, 3, 31), open: 120.0, high: 125.0, low: 115.0, close: 120.0) }

      it "correctly counts investments with exact dates, handling end-of-month edge cases" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: test_start_date,
          end_date: test_end_date,
          frequency: :monthly
        ).call

        # Should count: Jan 31, Feb 29 (last day of Feb), Mar 31 = 3 investments
        expect(result[:investment_count]).to eq(3)
        expect(result[:total_invested]).to eq(amount * 3)
      end
    end

    context "when no price exists on the exact investment date" do
      it "falls back to the closest prior date price" do
        fallback_stock = create(:stock)
        prior_price = 80.0
        create(:stock_value, asset: fallback_stock, date: Date.new(2024, 1, 10), open: 80.0, high: 85.0, low: 75.0, close: prior_price)

        result = described_class.new(
          asset: fallback_stock,
          amount: amount,
          start_date: Date.new(2024, 1, 15),
          end_date: Date.new(2024, 1, 15),
          frequency: :monthly
        ).call

        expect(result[:final_price]).to eq(prior_price)
        expect(result[:investment_count]).to eq(1)
      end
    end

    context "investment_count with quick-select periods" do
      it "counts 1 investment for a 1-month period with monthly frequency" do
        s = create(:stock)
        create(:stock_value, asset: s, date: Date.new(2026, 3, 20), close: 100.0, open: 100.0, high: 105.0, low: 95.0)

        result = described_class.new(
          asset: s,
          amount: amount,
          start_date: Date.new(2026, 3, 20),
          end_date: Date.new(2026, 4, 20),
          frequency: :monthly
        ).call

        expect(result[:investment_count]).to eq(1)
        expect(result[:total_invested]).to eq(amount)
      end

      it "counts 12 investments for a 1-year period with monthly frequency" do
        s = create(:stock)
        create(:stock_value, asset: s, date: Date.new(2025, 4, 20), close: 100.0, open: 100.0, high: 105.0, low: 95.0)

        result = described_class.new(
          asset: s,
          amount: amount,
          start_date: Date.new(2025, 4, 20),
          end_date: Date.new(2026, 4, 20),
          frequency: :monthly
        ).call

        expect(result[:investment_count]).to eq(12)
        expect(result[:total_invested]).to eq(amount * 12)
      end

      it "counts 1 investment for a 1-year period with yearly frequency" do
        s = create(:stock)
        create(:stock_value, asset: s, date: Date.new(2025, 4, 20), close: 100.0, open: 100.0, high: 105.0, low: 95.0)

        result = described_class.new(
          asset: s,
          amount: amount,
          start_date: Date.new(2025, 4, 20),
          end_date: Date.new(2026, 4, 20),
          frequency: :yearly
        ).call

        expect(result[:investment_count]).to eq(1)
        expect(result[:total_invested]).to eq(amount)
      end
    end

    context "with string frequency parameter" do
      let!(:stock_value) { create(:stock_value, asset: stock, date: start_date, open: 100.0, high: 105.0, low: 95.0, close: 100.0) }

      it "accepts 'monthly' as a string and coerces it to a symbol" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: start_date,
          end_date: start_date,
          frequency: "monthly"
        ).call

        expect(result).to be_present
        expect(result[:frequency]).to eq(:monthly)
      end

      it "accepts 'yearly' as a string and coerces it to a symbol" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: start_date,
          end_date: start_date,
          frequency: "yearly"
        ).call

        expect(result).to be_present
        expect(result[:frequency]).to eq(:yearly)
      end
    end

    context "with leap year edge case" do
      let(:test_start_date) { Date.new(2024, 2, 29) }
      let(:test_end_date) { Date.new(2024, 4, 29) }
      let!(:stock_value1) { create(:stock_value, asset: stock, date: Date.new(2024, 2, 29), open: 100.0, high: 105.0, low: 95.0, close: 100.0) }
      let!(:stock_value2) { create(:stock_value, asset: stock, date: Date.new(2024, 3, 29), open: 110.0, high: 115.0, low: 105.0, close: 110.0) }
      let!(:stock_value3) { create(:stock_value, asset: stock, date: Date.new(2024, 4, 29), open: 120.0, high: 125.0, low: 115.0, close: 120.0) }

      it "correctly handles leap year dates, not counting end_date as investment" do
        result = described_class.new(
          asset: stock,
          amount: amount,
          start_date: test_start_date,
          end_date: test_end_date,
          frequency: :monthly
        ).call

        # end_date (Apr 29) equals the next investment date after Mar 29 — only 2 investments
        expect(result[:investment_count]).to eq(2)
      end
    end
  end
end
