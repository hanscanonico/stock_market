# frozen_string_literal: true

require "rails_helper"

RSpec.describe Stock, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:stock_values).dependent(:destroy) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:symbol) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:symbol) }
  end

  describe "scopes" do
    let!(:sp500_stock) { create(:stock, index: "S&P 500") }
    let!(:nasdaq_stock) { create(:stock, index: "NASDAQ") }

    describe ".by_index" do
      it "returns stocks for a specific index" do
        expect(Stock.by_index("S&P 500")).to include(sp500_stock)
        expect(Stock.by_index("S&P 500")).not_to include(nasdaq_stock)
      end
    end
  end

  describe "#latest_stock_value" do
    let(:stock) { create(:stock) }

    context "when stock has no values" do
      it "returns nil" do
        expect(stock.latest_stock_value).to be_nil
      end
    end

    context "when stock has values" do
      let!(:old_value) { create(:stock_value, stock: stock, date: 1.week.ago) }
      let!(:new_value) { create(:stock_value, stock: stock, date: 1.day.ago) }

      it "returns the most recent stock value" do
        expect(stock.latest_stock_value).to eq(new_value)
      end
    end
  end
end
