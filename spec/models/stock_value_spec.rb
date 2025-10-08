# frozen_string_literal: true

require "rails_helper"

RSpec.describe StockValue, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:stock) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:date) }
    it { is_expected.to validate_presence_of(:open) }
    it { is_expected.to validate_presence_of(:high) }
    it { is_expected.to validate_presence_of(:low) }
    it { is_expected.to validate_presence_of(:close) }
    it { is_expected.to validate_presence_of(:volume) }
    it "validates uniqueness of date scoped to stock_id" do
      stock = create(:stock)
      create(:stock_value, stock: stock, date: Date.current)
      duplicate_value = build(:stock_value, stock: stock, date: Date.current)
      expect(duplicate_value).not_to be_valid
      expect(duplicate_value.errors[:date]).to include("has already been taken")
    end

    it "validates numericality of price fields" do
      stock_value = build(:stock_value, open: -1)
      expect(stock_value).not_to be_valid
      expect(stock_value.errors[:open]).to include("must be greater than or equal to 0")
    end

    it "validates numericality of volume" do
      stock_value = build(:stock_value, volume: -1)
      expect(stock_value).not_to be_valid
      expect(stock_value.errors[:volume]).to include("must be greater than or equal to 0")
    end
  end

  describe "scopes" do
    let(:stock) { create(:stock) }
    let!(:old_value) { create(:stock_value, stock: stock, date: 1.week.ago) }
    let!(:new_value) { create(:stock_value, stock: stock, date: 1.day.ago) }

    describe ".recent" do
      it "orders by date descending" do
        expect(stock.stock_values.recent).to eq([new_value, old_value])
      end
    end

    describe ".latest" do
      it "returns the most recent stock value" do
        expect(stock.stock_values.latest.first).to eq(new_value)
      end
    end

    describe ".by_date_range" do
      it "returns values within the specified date range" do
        start_date = 2.days.ago
        end_date = Date.current
        result = stock.stock_values.by_date_range(start_date, end_date)
        expect(result).to include(new_value)
        expect(result).not_to include(old_value)
      end

      context "when both dates are nil" do
        it "returns all values" do
          result = stock.stock_values.by_date_range(nil, nil)
          expect(result).to include(old_value, new_value)
        end
      end

      context "when start_date is nil" do
        it "returns all values up to end_date" do
          end_date = 2.days.ago
          result = stock.stock_values.by_date_range(nil, end_date)
          expect(result).not_to include(new_value)
          expect(result).to include(old_value)
        end
      end

      context "when end_date is nil" do
        it "returns all values from start_date onwards" do
          start_date = 2.days.ago
          result = stock.stock_values.by_date_range(start_date, nil)
          expect(result).to include(new_value)
          expect(result).not_to include(old_value)
        end
      end
    end
  end

  describe "#daily_return" do
    let(:stock_value) { build(:stock_value, open: 100.0, close: 105.0) }

    it "calculates the daily return percentage" do
      expect(stock_value.daily_return).to eq(5.0)
    end

    context "when open is zero" do
      let(:stock_value) { build(:stock_value, open: 0, close: 105.0) }

      it "returns nil" do
        expect(stock_value.daily_return).to be_nil
      end
    end
  end

  describe "#price_change" do
    let(:stock_value) { build(:stock_value, open: 100.0, close: 105.0) }

    it "calculates the price change" do
      expect(stock_value.price_change).to eq(5.0)
    end
  end
end
