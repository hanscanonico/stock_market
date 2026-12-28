# frozen_string_literal: true

require "rails_helper"

RSpec.describe Investments::SimulationCalculatorService do
  let(:stock) { create(:stock) }
  let(:amount) { 100.0 }
  let(:start_date) { 1.year.ago.to_date }
  let(:end_date) { Date.current }

  describe "#call" do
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

    context "with a single purchase" do
      def invest_once(from, to) = described_class.call(asset: stock, amount: amount, start_date: from, end_date: to, frequency: :once)

      before do
        create(:stock_value, asset: stock, date: Date.new(2023, 3, 3), close: 50.0)
        create(:stock_value, asset: stock, date: Date.new(2023, 3, 6), close: 40.0)
        create(:stock_value, asset: stock, date: Date.new(2026, 3, 6), close: 200.0)
      end

      it "buys once, however long it is held", :aggregate_failures do
        result = invest_once(Date.new(2023, 3, 6), Date.new(2026, 3, 9))

        expect(result).to include(investment_count: 1, total_invested: 100.0, total_shares: 2.5, final_value: 500.0, gain_loss_percent: 400.0,
                                  average_price: 40.0, start_date: Date.new(2023, 3, 6))
        expect(result[:chart_data][:labels]).to eq(%w[2023-03-06 2026-03-06])
        expect(result[:chart_data][:datasets].pluck(:data)).to eq([[100.0, 100.0], [100.0, 500.0]])
      end

      it "buys at the close before a weekend, and at the next price where we have none so near", :aggregate_failures do
        expect(invest_once(Date.new(2023, 3, 4), Date.new(2026, 3, 9))).to include(average_price: 50.0, start_date: Date.new(2023, 3, 3))
        expect(invest_once(Date.new(2001, 1, 1), Date.new(2026, 3, 9))).to include(average_price: 50.0, start_date: Date.new(2023, 3, 3))
        expect(invest_once(Date.new(2023, 3, 16), Date.new(2026, 3, 9))).to include(average_price: 40.0, start_date: Date.new(2023, 3, 6))
        expect(invest_once(Date.new(2023, 3, 17), Date.new(2026, 3, 9))).to include(average_price: 200.0, start_date: Date.new(2026, 3, 6))
      end

      it "draws the day it was made on, before the weekend it was asked for" do
        chart = invest_once(Date.new(2023, 3, 4), Date.new(2026, 3, 9))[:chart_data]

        expect(chart[:labels].zip(*chart[:datasets].pluck(:data)))
          .to eq([["2023-03-03", 100.0, 100.0], ["2023-03-06", 100.0, 80.0], ["2026-03-06", 100.0, 400.0]])
      end

      it "has no result before the first price, or once the asset is no longer quoted", :aggregate_failures do
        expect(invest_once(Date.new(2001, 1, 1), Date.new(2002, 1, 1))).to be_nil
        expect(invest_once(Date.new(2026, 4, 1), Date.new(2026, 5, 1))).to be_nil
      end
    end

    context "with a yearly purchase dated before the first bar" do
      before do
        create(:stock_value, asset: stock, date: Date.new(2023, 3, 1), close: 50.0)
        create(:stock_value, asset: stock, date: Date.new(2024, 3, 1), close: 100.0)
      end

      it "makes only the purchases that have a price, and starts at the first" do
        result = described_class.call(asset: stock, amount: amount, start_date: Date.new(2022, 6, 1),
                                      end_date: Date.new(2024, 6, 15), frequency: :yearly)

        expect(result).to include(investment_count: 2, total_invested: 200.0, total_shares: 3.0, final_value: 300.0,
                                  gain_loss: 100.0, gain_loss_percent: 50.0, average_price: be_within(1e-4).of(66.6667),
                                  start_date: Date.new(2023, 6, 1))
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
      let(:test_end_date) { Date.new(2024, 4, 1) }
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

        # Jan 31, Feb 29 (last day of February), Mar 31
        expect(result[:investment_count]).to eq(3)
        expect(result[:total_invested]).to eq(amount * 3)
        expect(result[:total_shares]).to eq([100.0, 110.0, 120.0].sum { |close| amount / close }.round(6))
      end
    end

    context "with a start day that a shorter month cuts short" do
      def simulate(start_date:, end_date:, frequency: :monthly)
        described_class.call(asset: stock, amount: amount, start_date: start_date, end_date: end_date,
                             frequency: frequency)
      end

      def bars(prices)
        prices.each { |date, close| create(:stock_value, asset: stock, date: Date.parse(date), close: close) }
      end

      it "returns to the 31st in every month long enough for it" do
        bars("2024-01-31" => 100.0, "2024-02-29" => 100.0, "2024-03-29" => 50.0, "2024-03-31" => 200.0,
             "2024-04-29" => 50.0, "2024-04-30" => 200.0, "2024-05-29" => 50.0, "2024-05-31" => 200.0)

        result = simulate(start_date: Date.new(2024, 1, 31), end_date: Date.new(2024, 6, 1))
        invested = result[:chart_data][:datasets].find { |dataset| dataset[:key] == :cumulative_invested }[:data]
        invested_on = result[:chart_data][:labels].zip(invested).to_h

        expect(result).to include(investment_count: 5, total_shares: 3.5)
        expect(invested_on.values_at("2024-03-29", "2024-03-31")).to eq([200.0, 300.0])
      end

      it "returns to the 30th after February" do
        bars("2023-12-30" => 100.0, "2024-01-30" => 100.0, "2024-02-29" => 100.0, "2024-03-29" => 50.0,
             "2024-03-30" => 200.0, "2024-04-29" => 50.0, "2024-04-30" => 200.0)

        result = simulate(start_date: Date.new(2023, 12, 30), end_date: Date.new(2024, 5, 1))

        expect(result).to include(investment_count: 5, total_shares: 4.0)
      end

      it "buys on 29 February again in the next leap year" do
        bars("2020-02-29" => 100.0, "2021-02-28" => 100.0, "2022-02-28" => 100.0, "2023-02-28" => 100.0,
             "2024-02-28" => 50.0, "2024-02-29" => 200.0)

        result = simulate(start_date: Date.new(2020, 2, 29), end_date: Date.new(2024, 3, 1), frequency: :yearly)

        expect(result).to include(investment_count: 5, total_shares: 4.5)
      end

      context "with the end date between the shortened day and the start day" do
        it "leaves out the purchase that falls after the end date" do
          bars("2024-01-31" => 100.0, "2024-02-29" => 100.0, "2024-03-29" => 50.0)

          result = simulate(start_date: Date.new(2024, 1, 31), end_date: Date.new(2024, 3, 30))

          expect(result).to include(investment_count: 2, total_shares: 2.0, total_invested: 200.0)
        end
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
